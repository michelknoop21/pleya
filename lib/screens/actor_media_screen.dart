import 'dart:async';

import 'package:flutter/material.dart';
import '../mixins/follows_hidden_libraries.dart';
import '../media/ids.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import '../media/library_query.dart';
import '../media/media_backend.dart';
import '../media/media_item.dart';
import '../media/media_kind.dart';
import '../media/media_server_client.dart';
import '../mixins/deletion_aware.dart';
import '../mixins/paginated_item_loader.dart';
import '../mixins/refreshable.dart';
import '../providers/multi_server_provider.dart';
import '../navigation/tv/tv_content_route_registry.dart';
import '../navigation/tv/tv_navigation_coordinator.dart';
import '../services/recommendations/library_visibility.dart';
import '../services/settings_service.dart';
import '../utils/deletion_notifier.dart';
import '../utils/app_logger.dart';
import '../utils/error_message_utils.dart';
import '../utils/media_navigation_helper.dart';
import '../utils/media_server_http_client.dart';
import '../utils/platform_detector.dart';
import '../utils/provider_extensions.dart';
import '../utils/snackbar_helper.dart';
import '../widgets/desktop_app_bar.dart';
import '../widgets/settings_builder.dart';
import '../widgets/tv/tv_person_credit_card.dart';
import '../widgets/optimized_media_image.dart';
import '../utils/media_image_helper.dart';
import '../i18n/strings.g.dart';
import 'base_media_list_detail_screen.dart';
import 'focusable_detail_screen_mixin.dart';
import '../mixins/grid_focus_node_mixin.dart';
import '../focus/focusable_action_bar.dart';
import 'tv/tv_person_screen.dart';

/// Opens a person inside the TV shell, or returns null when there is none, as
/// [openTvContentRoute] does. [build] gets the key through which the shell puts
/// the remote back on the title that was opened.
Future<Object?>? openTvPersonRoute({
  required String serverId,
  required String personId,
  required ActorMediaScreen Function(Key? key) build,
  TvFocusRestoreTarget? restoreTarget,
}) {
  final screenKey = GlobalKey();
  return openTvContentRoute(
    id: 'tvPerson_${serverId}_$personId',
    builder: (_) => build(screenKey),
    restoreTarget: restoreTarget,
    screenKey: screenKey,
  );
}

/// Screen to browse all media featuring a specific actor.
class ActorMediaScreen extends StatefulWidget {
  final String actorName;
  final String personId;
  final String? actorThumb;
  final String? characterName;
  final String serverId;
  final String? serverName;
  final MediaBackend backend;

  const ActorMediaScreen({
    super.key,
    required this.actorName,
    required this.personId,
    this.actorThumb,
    this.characterName,
    required this.serverId,
    this.serverName,
    required this.backend,
  });

  @override
  State<ActorMediaScreen> createState() => _ActorMediaScreenState();
}

class _ActorMediaScreenState extends BaseMediaListDetailScreen<ActorMediaScreen>
    with
        GridFocusNodeMixin<ActorMediaScreen>,
        FocusableDetailScreenMixin<ActorMediaScreen>,
        PaginatedItemLoader<MediaItem, ActorMediaScreen>,
        DeletionAware<ActorMediaScreen>,
        FollowsHiddenLibraries<ActorMediaScreen>
    implements FocusableTab, TvFocusRestoreHost {
  static const int _pageSize = 200;

  /// Tracked separately from [PaginatedItemLoader]'s private loading state,
  /// same split MOC-24's `CollectionDetailScreen` uses: `ensureIndexLoaded`
  /// is fire-and-forget, so this is reset from [onPageLoaded] rather than
  /// awaited.
  bool _isLoadingMoreOnTv = false;

  /// Titles that left the list, so a page asked for before one did is noticed.
  int _removals = 0;

  final _tvPersonKey = GlobalKey<TvPersonScreenState>();

  /// Both answer the TV shell, which asks them through the route's screen key.
  @override
  void focusActiveTabIfReady() => _tvPersonKey.currentState?.focusEntry();

  @override
  bool restoreTvFocus(TvFocusRestoreTarget target) => _tvPersonKey.currentState?.focusItem(target.itemId) ?? false;

  /// A title deleted from its menu or its own page leaves the TV grid at once.
  /// The other platforms keep what they had.
  @override
  void onHiddenLibrariesChanged(Set<String> hiddenKeys) => unawaited(loadItems());

  @override
  Set<String>? get deletionIds =>
      PlatformDetector.isTV() ? {for (final item in loadedItems.values) item.id} : const <String>{};

  @override
  String? get deletionServerId => widget.serverId;

  @override
  void onDeletionEvent(DeletionEvent event) {
    if (event.isDownloadOnly) return;
    final index = loadedItems.entries.where((entry) => entry.value.id == event.itemId).firstOrNull?.key;
    if (index == null) return;
    _removals++;
    setState(() => removeLoadedItemAndShift(index));
  }

  @override
  void onPageLoaded(int start, List<MediaItem> items) {
    if (_isLoadingMoreOnTv) setState(() => _isLoadingMoreOnTv = false);
  }

  @override
  MediaItem get mediaItem => MediaItem(
    id: '',
    backend: widget.backend,
    kind: MediaKind.unknown,
    serverId: widget.serverId,
    serverName: widget.serverName,
  );

  @override
  String? get itemServerId => widget.serverId;

  @override
  String get title => widget.actorName;

  @override
  String get emptyMessage => t.discover.noContentAvailable;

  @override
  bool get hasItems => totalSize > 0;

  @override
  void dispose() {
    disposePagination();
    disposeFocusResources();
    super.dispose();
  }

  MediaServerClient get _mediaClient => context.getMediaClientForServer(ServerId(widget.serverId));

  @override
  Future<LibraryPage<MediaItem>> fetchPage(int start, int size, AbortController? abort) async {
    final client = _mediaClient;
    final service = context.read<MultiServerProvider>().aggregationService;
    final serverId = client.serverId.toString();
    final filter = await context.profileLibraryFilter(client);
    if (hiddenKeysOf(serverId, filter.hiddenKeys).isNotEmpty) {
      // Everything in one page: what is left out would be a gap in a page, and
      // the total would count it.
      final items = await fetchAdmittedPersonMedia(
        client,
        widget.personId,
        filter,
        abort: abort,
        placed: (items) => service.admittedTitles(client, items, filter),
      );
      return LibraryPage(items: items.skip(start).toList(), totalCount: items.length, offset: start);
    }
    while (true) {
      final removals = _removals;
      final page = await client.fetchPersonMediaPage(widget.personId, start: start, size: size, abort: abort);
      // A title deleted meanwhile moved every later one up: read it again.
      if (!mounted || removals == _removals) return page;
    }
  }

  @override
  void updateItemInLists(String itemId, MediaItem updatedItem) {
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
      setState(() {
        items = loadedItems.values.toList();
        isLoading = false;
      });
      appLogger.d('Loaded ${loadedItems.length} of $totalSize items for actor: ${widget.actorName}');
      autoFocusFirstItemAfterLoad();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        errorMessage = friendlyError(e, context: widget.actorName);
        isLoading = false;
      });
    }
  }

  @override
  List<FocusableAction> getAppBarActions() {
    return [];
  }

  Widget _buildActorHeader() {
    final theme = Theme.of(context);
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(40),
              child: OptimizedMediaImage(
                client: _mediaClient,
                imagePath: widget.actorThumb,
                width: 80,
                height: 80,
                fit: BoxFit.cover,
                imageType: ImageType.avatar,
                fallbackIcon: Symbols.person_rounded,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: .start,
                children: [
                  Text(
                    widget.actorName,
                    style: theme.textTheme.headlineSmall?.copyWith(fontWeight: .bold),
                    maxLines: 2,
                    overflow: .ellipsis,
                  ),
                  if (widget.characterName != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      widget.characterName!,
                      style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      maxLines: 1,
                      overflow: .ellipsis,
                    ),
                  ],
                  if (totalSize > 0) ...[
                    const SizedBox(height: 4),
                    Text(
                      totalSize == 1 ? t.unifiedCatalog.oneTitle : t.unifiedCatalog.titleCount(count: totalSize),
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (PlatformDetector.isAppleTV()) return _buildTvPerson(context);
    if (PlatformDetector.isTV()) {
      // Android TV keeps what its old page had: Volledige tv-kaarten, the new
      // badge, the unwatched count and the full spoken label.
      return SettingsBuilder(
        prefs: const [SettingsService.tvFullCardLayout, SettingsService.showUnwatchedCount],
        builder: (context) => _buildTvPerson(
          context,
          imageOnlyCards: SettingsService.instance.read(SettingsService.tvFullCardLayout),
          markers: TvPersonCreditMarkers(
            newBadge: true,
            unwatchedCount: SettingsService.instance.read(SettingsService.showUnwatchedCount),
            fullLabel: true,
          ),
        ),
      );
    }

    return buildDetailScaffold(
      slivers: [
        CustomAppBar(title: Text(widget.actorName), pinned: true, actions: buildFocusableAppBarActions()),
        _buildActorHeader(),
        ...buildStateSlivers(),
        if (hasItems)
          buildSparseFocusableGrid(
            totalItems: totalSize,
            itemAt: (index) => loadedItems[index],
            onRefresh: updateItem,
            onSkeletonVisible: (index) => ensureIndexLoaded(index, pageSize: _pageSize),
          ),
      ],
    );
  }

  /// MOC-25 (PB-14): see `tv/tv_person_screen.dart` for the composition and
  /// for what it deliberately leaves out. This screen keeps owning the data
  /// (paginated filmography); only presentation moves to the TV widget, the
  /// same split MOC-24's `CollectionDetailScreen._buildTvCollection` uses.
  Widget _buildTvPerson(
    BuildContext context, {
    bool imageOnlyCards = false,
    TvPersonCreditMarkers markers = const TvPersonCreditMarkers(),
  }) {
    // Pages are fetched in order, so this is everything, except right after a
    // delete during a fetch: that leaves a gap, which `_loadMoreOnTv` fills.
    final loadedList = [for (var i = 0; i < _denseCount; i++) loadedItems[i]!];

    return TvPersonScreen(
      key: _tvPersonKey,
      actorName: widget.actorName,
      actorThumb: widget.actorThumb,
      characterName: widget.characterName,
      items: loadedList,
      totalSize: totalSize,
      isLoading: isLoading,
      isLoadingMore: _isLoadingMoreOnTv,
      errorMessage: errorMessage,
      client: _mediaClient,
      onRetry: loadItems,
      onLoadMore: _loadMoreOnTv,
      onSelectItem: _openOnTv,
      onRefreshItem: updateItem,
      imageOnlyCards: imageOnlyCards,
      markers: markers,
    );
  }

  Future<void> _openOnTv(MediaItem item) async {
    final result = await navigateToMediaItem(
      context,
      item,
      onRefresh: updateItem,
      restoreTarget: TvFocusRestoreTarget(itemId: item.id),
    );
    if (result == MediaNavigationResult.unsupported && mounted) {
      showAppSnackBar(context, t.messages.musicNotSupported);
    }
  }

  /// How many titles are loaded from the start without a gap.
  int get _denseCount {
    var count = 0;
    while (loadedItems.containsKey(count)) {
      count++;
    }
    return count;
  }

  void _loadMoreOnTv() {
    final next = _denseCount;
    if (_isLoadingMoreOnTv || next >= totalSize) return;
    setState(() => _isLoadingMoreOnTv = true);
    ensureIndexLoaded(next, pageSize: _pageSize);
  }
}
