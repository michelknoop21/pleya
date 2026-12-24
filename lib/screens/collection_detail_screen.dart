import 'package:flutter/material.dart';
import '../media/collection_ownership.dart';
import '../media/ids.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import '../focus/focusable_action_bar.dart';
import '../media/library_query.dart';
import '../media/media_item.dart';
import '../mixins/paginated_item_loader.dart';
import '../navigation/tv/tv_navigation_coordinator.dart';
import '../providers/download_provider.dart';
import '../providers/multi_server_provider.dart';
import '../utils/app_logger.dart';
import '../utils/dialogs.dart';
import '../utils/download_utils.dart';
import '../utils/media_navigation_helper.dart';
import '../utils/platform_detector.dart';
import '../utils/media_server_http_client.dart';
import '../utils/snackbar_helper.dart';
import '../widgets/desktop_app_bar.dart';
import '../widgets/notice/notice_controller.dart';
import '../media/unified/source_row_descriptor.dart' show backendDisplayLabel;
import '../i18n/strings.g.dart';
import 'base_media_list_detail_screen.dart';
import 'focusable_detail_screen_mixin.dart';
import '../mixins/grid_focus_node_mixin.dart';
import '../services/playlist_items_loader.dart';
import 'tv/tv_collection_screen.dart';
import '../utils/error_message_utils.dart';

/// Screen to display the contents of a collection
class CollectionDetailScreen extends StatefulWidget {
  final MediaItem collection;

  const CollectionDetailScreen({super.key, required this.collection});

  @override
  State<CollectionDetailScreen> createState() => _CollectionDetailScreenState();
}

class _CollectionDetailScreenState extends BaseMediaListDetailScreen<CollectionDetailScreen>
    with
        GridFocusNodeMixin<CollectionDetailScreen>,
        FocusableDetailScreenMixin<CollectionDetailScreen>,
        PaginatedItemLoader<MediaItem, CollectionDetailScreen>
    implements TvFocusRestoreHost {
  static const int _pageSize = 200;

  /// Tracked separately from [PaginatedItemLoader]'s private loading state:
  /// `ensureIndexLoaded` is fire-and-forget, so this is reset from
  /// [onPageLoaded] rather than awaited.
  bool _isLoadingMoreOnTv = false;

  final _tvCollectionKey = GlobalKey<TvCollectionScreenState>();

  /// Back from a title opened in the TV grid. False on the other layout, which
  /// restores its own focus.
  @override
  bool restoreTvFocus(TvFocusRestoreTarget target) => _tvCollectionKey.currentState?.focusItem(target.itemId) ?? false;

  @override
  void onPageLoaded(int start, List<MediaItem> items) {
    if (_isLoadingMoreOnTv) setState(() => _isLoadingMoreOnTv = false);
  }

  @override
  MediaItem get mediaItem => widget.collection;

  @override
  String? get itemServerId => widget.collection.serverId;

  @override
  String get title => widget.collection.title!;

  @override
  String get emptyMessage => t.collections.empty;

  @override
  bool get hasItems => totalSize > 0;

  @override
  void dispose() {
    disposePagination();
    disposeFocusResources();
    super.dispose();
  }

  @override
  Future<LibraryPage<MediaItem>> fetchPage(int start, int size, AbortController? abort) {
    return mediaClient.fetchCollectionPage(
      widget.collection.id,
      start: start,
      size: size,
      abort: abort,
      libraryId: widget.collection.libraryId,
      libraryTitle: widget.collection.libraryTitle,
    );
  }

  @override
  void updateItemInLists(String itemId, MediaItem updatedItem) {
    // Search [loadedItems] (not the flat [items] snapshot, which only has
    // the first page) so refreshing an item at a scrolled-in position updates
    // the grid in place.
    for (final entry in loadedItems.entries) {
      if (entry.value.id == itemId) {
        loadedItems[entry.key] = updatedItem;
        return;
      }
    }
  }

  @override
  Future<void> loadItems() async {
    setState(() {
      isLoading = true;
      errorMessage = null;
      items = [];
      resetPaginationState();
    });
    try {
      final initialPage = await loadInitialPageWithStatus(_pageSize);
      if (!initialPage.applied || !mounted) return;
      // Mirror loadedItems into base-class [items] once so state-sliver checks
      // (items.isEmpty vs items.isEmpty && isLoading) pick the right branch.
      // Further pages only update loadedItems; items.isEmpty stays false.
      setState(() {
        items = loadedItems.values.toList();
        isLoading = false;
      });
      appLogger.d('Loaded ${loadedItems.length} of $totalSize items for collection: ${widget.collection.title}');
      autoFocusFirstItemAfterLoad();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        errorMessage = friendlyError(e, context: widget.collection.title);
        isLoading = false;
      });
    }
  }

  @override
  List<FocusableAction> getAppBarActions() {
    final ruleKey = _collectionSyncRuleKey();
    // Select the specific bool we care about so unrelated DownloadProvider
    // ticks (e.g. active download progress) don't rebuild the app bar.
    final hasRule = context.select<DownloadProvider, bool>((p) => p.hasSyncRule(ruleKey));

    return [
      if (hasItems) ...[
        FocusableAction(icon: Symbols.play_arrow_rounded, tooltip: t.common.play, onPressed: playItems),
        FocusableAction(icon: Symbols.shuffle_rounded, tooltip: t.common.shuffle, onPressed: shufflePlayItems),
      ],
      if (!PlatformDetector.isAppleTV())
        FocusableAction(
          icon: hasRule ? Symbols.sync_rounded : Symbols.download_rounded,
          tooltip: hasRule ? t.downloads.manageSyncRule : t.downloads.downloadNow,
          onPressed: hasRule ? _manageCollectionSyncRule : _downloadCollection,
          iconColor: hasRule ? Colors.teal : null,
        ),
      if (!PlatformDetector.isAppleTV() && hasRule)
        FocusableAction(
          icon: Symbols.sync_disabled_rounded,
          tooltip: t.downloads.removeSyncRule,
          onPressed: _removeCollectionSyncRule,
        ),
      if (_canManageCollection)
        FocusableAction(
          icon: Symbols.delete_rounded,
          tooltip: t.common.delete,
          onPressed: _deleteCollection,
          iconColor: Colors.red,
        ),
    ];
  }

  Future<void> _downloadCollection() async {
    if (!hasItems) {
      showErrorSnackBar(context, t.collections.empty);
      return;
    }

    final downloadProvider = context.read<DownloadProvider>();
    try {
      final allItems = await fetchAllCollectionItemsPaged(
        mediaClient,
        widget.collection.id,
        libraryId: widget.collection.libraryId,
        libraryTitle: widget.collection.libraryTitle,
      );
      if (!mounted) return;
      final result = await showCollectionDownloadOptionsAndQueue(
        context,
        collectionMetadata: widget.collection,
        items: allItems,
        client: mediaClient,
        downloadProvider: downloadProvider,
      );
      if (result == null || !mounted) return;
      showSuccessSnackBar(context, result.toSnackBarMessage());
    } catch (e) {
      appLogger.e('Failed to queue collection download', error: e);
      if (mounted) {
        showErrorSnackBar(context, friendlyError(e));
      }
    }
  }

  Future<void> _manageCollectionSyncRule() =>
      manageSyncRule(context, downloadProvider: context.read<DownloadProvider>(), globalKey: _collectionSyncRuleKey());

  Future<void> _removeCollectionSyncRule() => removeSyncRuleAndSnack(
    context,
    downloadProvider: context.read<DownloadProvider>(),
    globalKey: _collectionSyncRuleKey(),
    displayTitle: widget.collection.displayTitle,
  );

  String _collectionSyncRuleKey() {
    final serverId = widget.collection.serverId ?? mediaClient.serverId;
    return context.read<DownloadProvider>().syncRuleKeyForClient(
      mediaClient,
      widget.collection.id,
      serverId: ServerId(serverId),
    );
  }

  /// Collections are canonical server data: only the server's owner may
  /// delete one or change its membership, and nobody else sees the actions.
  /// Read during build and subscribed, so a role change (rebind or health
  /// probe) shows or hides the actions without leaving the screen.
  bool get _canManageCollection =>
      widget.collection.isOwnCollection &&
      context.select<MultiServerProvider, bool>(
        (p) => p.serverManager.canManageCollections(ServerId(widget.collection.serverId ?? mediaClient.serverId)),
      );

  Future<void> _deleteCollection() async {
    final confirmed = await showDeleteConfirmation(
      context,
      title: t.collections.deleteCollection,
      message: t.collections.deleteConfirm(title: widget.collection.displayTitle),
    );

    if (!confirmed) return;
    if (!mounted) return;

    try {
      // Backend-neutral [deleteCollection] reads `libraryId` from the
      // [MediaItem] for Plex's section-id; Jellyfin ignores it.
      final success = await mediaClient.deleteCollection(widget.collection);

      if (!mounted) return;

      if (success) {
        // `true` is the caller's "the list you came from is stale now" signal
        // (`MediaNavigationResult.listRefreshNeeded`). It has to reach that
        // caller through whichever mechanism opened this screen, so PB-1's
        // nested route completes with the same value a pop would have carried.
        dismissDetailScreen(true);
      } else {
        showErrorSnackBar(context, t.collections.deleteFailed);
      }
    } catch (e) {
      noticeController.show(noticeForError(e, context: widget.collection.title));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (PlatformDetector.isAppleTV()) return _buildTvCollection(context);

    return buildDetailScaffold(
      slivers: [
        CustomAppBar(title: Text(widget.collection.title!), actions: buildFocusableAppBarActions()),
        ...buildStateSlivers(),
        if (hasItems)
          buildSparseFocusableGrid(
            totalItems: totalSize,
            itemAt: (index) => loadedItems[index],
            onRefresh: updateItem,
            onSkeletonVisible: (index) => ensureIndexLoaded(index, pageSize: _pageSize),
            // Only a collection this viewer may change: the id is what offers
            // "remove from collection" on every card.
            collectionId: _canManageCollection ? widget.collection.id : null,
            onListRefresh: loadItems,
          ),
      ],
    );
  }

  /// MOC-24 (PB-13): see `tv/tv_collection_screen.dart` for the composition.
  /// This screen keeps owning the data and the actions; only presentation
  /// moves to the TV widget, the same split `MediaDetailScreen` uses for its
  /// own `_buildTvDetailScreen`.
  Widget _buildTvCollection(BuildContext context) {
    // PaginatedItemLoader only ever fetches sequentially here (initial page,
    // then `_loadMoreOnTv` appending at the end), so `loadedItems` is dense
    // from 0 and this is never sparse.
    final loadedList = [for (var i = 0; i < loadedItems.length; i++) loadedItems[i]!];

    final canManage = _canManageCollection;
    return TvCollectionScreen(
      key: _tvCollectionKey,
      collection: widget.collection,
      items: loadedList,
      totalSize: totalSize,
      isLoading: isLoading,
      isLoadingMore: _isLoadingMoreOnTv,
      errorMessage: errorMessage,
      client: mediaClient,
      backendLabel: backendDisplayLabel(mediaClient.backend, serverId: mediaClient.serverId),
      onRetry: loadItems,
      onLoadMore: _loadMoreOnTv,
      onPlay: playItems,
      onShuffle: shufflePlayItems,
      onDelete: canManage ? _deleteCollection : null,
      onSelectItem: (item) => navigateToMediaItem(
        context,
        item,
        onRefresh: updateItem,
        restoreTarget: TvFocusRestoreTarget(itemId: item.id),
      ),
      onRemoveItem: canManage ? _removeItemOnTv : null,
    );
  }

  void _loadMoreOnTv() {
    if (_isLoadingMoreOnTv || loadedItems.length >= totalSize) return;
    setState(() => _isLoadingMoreOnTv = true);
    ensureIndexLoaded(loadedItems.length, pageSize: _pageSize);
  }

  Future<void> _removeItemOnTv(MediaItem item) async {
    final confirmed = await showDeleteConfirmation(
      context,
      title: t.collections.removeFromCollection,
      message: t.collections.removeFromCollectionConfirm(title: item.displayTitle),
    );
    if (!confirmed || !mounted) return;

    try {
      final success = await mediaClient.removeFromCollection(collectionId: widget.collection.id, item: item);
      if (!mounted) return;
      if (success) {
        final index = loadedItems.entries.firstWhere((e) => e.value.id == item.id).key;
        setState(() => removeLoadedItemAndShift(index));
      } else {
        showErrorSnackBar(context, t.collections.removeFromCollectionFailed);
      }
    } catch (e) {
      appLogger.e('Failed to remove item from collection', error: e);
      if (mounted) showErrorSnackBar(context, t.collections.removeFromCollectionFailed);
    }
  }
}
