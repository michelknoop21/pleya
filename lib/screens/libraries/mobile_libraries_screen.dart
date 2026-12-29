/// The iPhone "Bibliotheken" picker, northstar 15
/// (`docs/assets/ios-unified/northstar/15-bibliotheken.png`).
///
/// The shared [LibrariesScreen] auto-selects the first visible library on the
/// phone and drops the user straight into its content — there is no picker
/// page, only the long-press [LibraryQuickPickerSheet] as a secondary switch.
/// That is a different screen than northstar 15 asks for: a dedicated landing
/// with server-filter chips, one card per library and a "recently added" rail
/// for the first catalogable one. Rather than growing the shared,
/// already-2000-line [LibrariesScreen] with a phone-only picker mode, this
/// follows the same split DEC-092 already made for TV's own
/// `TvLibrariesScreen`: a platform-specific screen next to the shared one,
/// which keeps serving desktop and TV unchanged.
///
/// Tapping a card hands off to the existing [LibrariesScreen] machinery
/// (persist the selection, then let it own its own tabs), rather than
/// duplicating library-content rendering here.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../assistant/assistant_tool_context.dart';
import '../../automation/automation_ids.dart';
import '../../automation/automation_node.dart';
import '../../automation/automation_screen.dart';
import '../../i18n/strings.g.dart';
import '../../media/ids.dart';
import '../../media/library_query.dart';
import '../../media/media_kind.dart';
import '../../media/media_library.dart';
import '../../media/unified/source_coverage_state.dart';
import '../../media/unified/unified_media_group.dart';
import '../../media/unified/unified_media_hub.dart';
import '../../media/unified/canonical_media_identity.dart';
import '../../media/unified/unified_media_source.dart';
import '../../media/unified/unified_route_context.dart';
import '../../media/unified/unified_watch_state.dart';
import '../../media/media_item.dart';
import '../../media/media_server_client.dart';
import '../../mixins/refreshable.dart';
import '../../providers/hidden_libraries_provider.dart';
import '../../providers/libraries_provider.dart';
import '../../providers/multi_server_provider.dart';
import '../../screens/tv/tv_unified_activation.dart';
import '../../services/unified_catalog/mobile_media_source_picker_route.dart';
import '../../services/storage_service.dart';
import '../../theme/mono_tokens.dart';
import '../../utils/app_logger.dart';
import '../../utils/content_utils.dart';
import '../../utils/library_grouping.dart';
import '../../utils/platform_detector.dart';
import '../../utils/provider_extensions.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/mobile/mobile_dense_title_row.dart';
import '../../widgets/mobile/mobile_media_rail.dart';
import '../../widgets/overlay_sheet.dart';
import '../../widgets/settings_section.dart' show settingsOutlineColor;
import '../big_p/big_p_ask_row.dart' show summonableBigP;
import '../settings/library_visibility_screen.dart';
import 'libraries_screen.dart';
import 'state_messages.dart';

/// Whether [library] can feed the "recently added" rail — the same
/// catalogable gate `TvLibrariesScreen.tvLibraryActionsFor` applies to
/// "Openen in catalogus", because only movie/show libraries answer a
/// recently-added-sorted content query the same way.
bool _isCatalogable(MediaLibrary library) => library.kind == MediaKind.movie || library.kind == MediaKind.show;

class MobileLibrariesScreen extends StatefulWidget {
  const MobileLibrariesScreen({
    super.key,
    required this.onBack,
    this.onOpenSearch,
    this.onOpenWatchlist,
    this.onLibrarySelected,
  });

  /// Returns to My Pleya. The phone's bottom bar has no slot of its own for
  /// this tab (DEC-104) — it always lights My Pleya instead — so an explicit
  /// back affordance is the only way out, the same reasoning `_closeSearch`
  /// documents for Zoeken.
  final VoidCallback onBack;

  /// Handed to the library page, whose header reaches both.
  final VoidCallback? onOpenSearch;
  final VoidCallback? onOpenWatchlist;

  /// Reports the library a card or [LibraryLoadable.loadLibraryByKey] opened,
  /// the same signal `LibrariesScreen.onLibrarySelected` gives `MainScreen` on
  /// desktop. Without it the quick picker in My Pleya never learns which
  /// library the phone has open and marks none or a stale one (issue #112).
  final ValueChanged<String>? onLibrarySelected;

  @override
  State<MobileLibrariesScreen> createState() => _MobileLibrariesScreenState();
}

class _MobileLibrariesScreenState extends State<MobileLibrariesScreen> implements LibraryLoadable {
  /// `globalKey -> totalCount`, populated lazily. Same technique and the same
  /// "failed once, not retried" contract as `TvLibrariesScreen._loadCountFor`:
  /// no client method returns a library's size without paging it.
  final Map<String, int> _counts = {};

  /// Null selects "Alle". Otherwise a `MediaLibrary.serverId`.
  String? _selectedServerId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadCounts());
  }

  Future<void> _loadCounts() async {
    if (!mounted) return;
    for (final library in context.read<LibrariesProvider>().libraries) {
      if (_counts.containsKey(library.globalKey)) continue;
      unawaited(_loadCountFor(library));
    }
  }

  Future<void> _loadCountFor(MediaLibrary library) async {
    try {
      final client = context.getMediaClientForLibrary(library);
      final page = await client.fetchLibraryPagedContent(
        library.id,
        query: const LibraryQuery(offset: 0, limit: 1),
        libraryKind: library.kind,
      );
      if (!mounted) return;
      setState(() => _counts[library.globalKey] = page.totalCount);
    } catch (e) {
      appLogger.d('MobileLibrariesScreen: count fetch failed for ${library.globalKey}: $e');
    }
  }

  /// The quick picker's way in (`MainScreen._selectLibrary`, issue #112). On
  /// the phone the libraries tab is this picker, not the shared
  /// `LibrariesScreen`, so a choice made in the sheet used to arrive at nobody
  /// and the user landed on the card grid. It now takes the same path as a tap
  /// on that library's card.
  ///
  /// Resolved from all libraries, hidden ones included, like
  /// `LibrariesScreen.loadLibraryByKey`; an unknown key opens nothing.
  @override
  void loadLibraryByKey(String libraryGlobalKey) {
    final libraries = context.read<LibrariesProvider>().libraries;
    final library = libraries.where((library) => library.globalKey == libraryGlobalKey).firstOrNull;
    if (library == null) return;
    unawaited(_openLibrary(library));
  }

  Future<void> _openLibrary(MediaLibrary library) async {
    final storage = await StorageService.getInstance();
    await storage.saveSelectedLibraryKey(library.globalKey);
    if (!mounted) return;
    widget.onLibrarySelected?.call(library.globalKey);
    await Navigator.push(
      context,
      MaterialPageRoute(
        // `MainScreen` installs the sheet host and this route is pushed beside
        // it, so the library page needs its own or every sheet in it is dead:
        // same defect, same fix as `MobileCatalogScreen` (CAT9).
        builder: (routeContext) => OverlaySheetHost(
          canPop: PlatformDetector.isHandheldIOS(routeContext),
          onSystemBack: () {
            final navigator = Navigator.of(routeContext);
            if (navigator.canPop()) navigator.pop();
          },
          child: LibrariesScreen(
            phoneLook: true,
            // Een wissel via de titel op de bibliotheekpagina moet de
            // snelkiezer ook bereiken, anders toont die een oude keuze.
            onLibrarySelected: widget.onLibrarySelected,
            onOpenSearch: widget.onOpenSearch,
            onOpenWatchlist: widget.onOpenWatchlist,
          ),
        ),
      ),
    );
  }

  void _manageLibraries() {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const LibraryVisibilityScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final hidden = context.watch<HiddenLibrariesProvider>();
    final librariesProvider = context.watch<LibrariesProvider>();
    final allLibraries = librariesProvider.libraries;
    final loadError = librariesProvider.errorMessage;
    final visible = allLibraries.where((library) => !hidden.isLibraryHidden(library.globalKey)).toList();
    final grouped = groupLibrariesByFirstAppearance(visible);
    final filtered = _selectedServerId == null ? visible : (grouped.byServer[_selectedServerId] ?? const []);
    final recentLibrary = filtered.where(_isCatalogable).firstOrNull;

    return AutomationScreen(
      id: AutomationIds.screenLibraryPicker,
      readiness: () => const AutomationReadiness.ready(),
      child: Scaffold(
        body: CustomScrollView(
          slivers: [
            // `CustomAppBar.onBackPressed` only shows a leading button when the
            // surrounding route itself can pop (`DesktopTopBar`'s own
            // `canPop` gate) — but this screen is a tab body inside
            // `MainScreen`'s single root route, which never pops. `SearchScreen`
            // hits the exact same problem for the same reason (I4) and solves it
            // by drawing its own unconditional `leading` on `DesktopSliverAppBar`
            // instead; this follows that precedent rather than inventing a
            // second one.
            //
            // Dense Library header (A-06): the count of the libraries shown
            // sits on the title's baseline.
            MobileDenseSliverAppBar(
              row: MobileDenseTitleRow(
                title: t.libraries.title,
                count: t.tvMyPleya.libraryCount(count: filtered.length),
                onBack: widget.onBack,
                actions: [TextButton(onPressed: _manageLibraries, child: Text(t.common.edit))],
              ),
            ),
            if (grouped.serverOrder.length > 1)
              SliverToBoxAdapter(
                child: _ServerFilterChips(
                  groups: grouped,
                  selectedServerId: _selectedServerId,
                  onSelected: (serverId) => setState(() => _selectedServerId = serverId),
                ),
              ),
            if (allLibraries.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: librariesProvider.isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : loadError != null
                    ? ErrorStateWidget(
                        message: loadError,
                        icon: Symbols.error_outline_rounded,
                        onRetry: librariesProvider.refresh,
                        retryLabel: t.common.retry,
                      )
                    : EmptyStateWidget(message: t.libraries.noLibrariesFound, icon: Symbols.video_library_rounded),
              )
            else if (filtered.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyStateWidget(
                  message: t.libraries.allLibrariesHidden,
                  icon: Symbols.visibility_off_rounded,
                  onAction: _manageLibraries,
                  actionLabel: t.libraries.manageLibraries,
                  actionIcon: Symbols.edit_rounded,
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.92,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => _LibraryPickerCard(
                      library: filtered[index],
                      index: index,
                      itemCount: _counts[filtered[index].globalKey],
                      onTap: () => _openLibrary(filtered[index]),
                    ),
                    childCount: filtered.length,
                  ),
                ),
              ),
            if (recentLibrary != null)
              SliverToBoxAdapter(
                child: _RecentlyAddedSection(
                  // Another library is another row: without the key the state,
                  // and with it the previous library's titles, stays put under
                  // the new heading when a server chip is tapped.
                  key: ValueKey(recentLibrary.globalKey),
                  library: recentLibrary,
                  onOpenLibrary: () => _openLibrary(recentLibrary),
                ),
              ),
            // Clears the floating glass tab bar: with glass on the main Scaffold
            // extends the body under it and reports its height as bottom padding.
            SliverPadding(padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 16)),
          ],
        ),
      ),
    );
  }
}

/// "Alle" plus one chip per server, in the same first-appearance order
/// [LibraryQuickPickerSheet] already uses for its server headers.
class _ServerFilterChips extends StatelessWidget {
  const _ServerFilterChips({required this.groups, required this.selectedServerId, required this.onSelected});

  final LibraryServerGroups groups;
  final String? selectedServerId;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(t.libraries.all),
              selected: selectedServerId == null,
              onSelected: (_) => onSelected(null),
            ),
          ),
          for (final serverId in groups.serverOrder)
            if (serverId.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(groups.byServer[serverId]!.first.serverName ?? serverId),
                  selected: selectedServerId == serverId,
                  onSelected: (_) => onSelected(serverId),
                ),
              ),
        ],
      ),
    );
  }
}

/// One card: icon tile, title, and a source line with an online/offline dot —
/// northstar 15's own shape, distinct from [MobileMediaCard]'s poster cards.
class _LibraryPickerCard extends StatelessWidget {
  const _LibraryPickerCard({required this.library, required this.index, required this.itemCount, required this.onTap});

  final MediaLibrary library;
  final int index;
  final int? itemCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final servers = context.watch<MultiServerProvider?>();
    final serverId = serverIdOrNull(library.serverId);
    final isOnline = serverId == null || (servers?.isServerOnline(serverId) ?? true);
    // As TV's "Vraag Big P": this library is what "scan deze" means.
    final bigP = summonableBigP(context);
    final libraryServerId = library.serverId;
    final askBigP = bigP == null || libraryServerId == null
        ? null
        : () => bigP.summon(
            context: AssistantScreenContext(serverId: libraryServerId, libraryId: library.id),
          );
    final countText = itemCount == null
        ? null
        : itemCount == 1
        ? t.libraries.oneItem
        : t.libraries.itemCount(count: '$itemCount');

    final card = AutomationNode(
      id: AutomationIds.libraryPickerCard,
      instance: '$index',
      role: 'grid.item',
      child: InkWell(
        onTap: onTap,
        onLongPress: askBigP,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: tokens(context).surfaceElevated,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: settingsOutlineColor(context)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(color: tokens(context).surface, borderRadius: BorderRadius.circular(10)),
                  child: Center(child: AppIcon(ContentTypeHelper.getLibraryIcon(library.kind.id), size: 32)),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                library.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(color: isOnline ? Colors.green : Colors.red, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      [?library.serverName, ?countText].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(color: tokens(context).textMuted),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    // The long-press, for a scenario: one node per library Big P can take.
    return askBigP == null
        ? card
        : AutomationNode(
            id: AutomationIds.bigpLibraryAsk,
            instance: '${library.serverId}:${library.id}',
            role: 'button',
            child: card,
          );
  }
}

/// "Recent toegevoegd in `<library>`", fetched on demand for one specific
/// library rather than a cross-server aggregation — the unified catalog's
/// grouping pipeline (with its identity-resolution network calls) exists to
/// dedupe the *same* title across several servers, which cannot happen
/// within a single library. Each item becomes its own single-source
/// [UnifiedMediaGroup] directly, the same shape `_buildSingleSourceGroup`
/// produces internally when `groupUnifiedMediaSources` sees an unpoolable
/// candidate — just without paying for a resolver call that has nothing to
/// resolve here.
class _RecentlyAddedSection extends StatefulWidget {
  const _RecentlyAddedSection({super.key, required this.library, required this.onOpenLibrary});

  final MediaLibrary library;
  final VoidCallback onOpenLibrary;

  @override
  State<_RecentlyAddedSection> createState() => _RecentlyAddedSectionState();
}

class _RecentlyAddedSectionState extends State<_RecentlyAddedSection> {
  static const int _cardLimit = 12;

  /// Plex answers with collections in between. Those are left out, so the row
  /// reads on until it has [_cardLimit] titles, over at most [_maxPages] pages:
  /// a library full of collections must not be read to the end.
  static const int _pageSize = 24;
  static const int _maxPages = 5;

  List<UnifiedMediaGroup>? _groups;
  bool _wasShown = true;
  int _latestLoad = 0;
  int _shownLoad = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  /// This screen stays mounted for as long as the app runs, so the row reads
  /// again whenever it comes back into view. [TickerMode] is off both while
  /// another tab shows (`MainScreen`'s `IndexedStack`) and while a page such as
  /// the library itself covers this one.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final shown = TickerMode.valuesOf(context).enabled;
    if (shown && !_wasShown) unawaited(_load());
    _wasShown = shown;
  }

  /// Keeps the current row until the new answer is in, and when it fails.
  Future<void> _load() async {
    if (!mounted) return;
    final load = ++_latestLoad;
    try {
      // Only this library's own server: another one can use the same library id.
      final client = context.tryGetMediaClientForServer(serverIdOrNull(widget.library.serverId));
      if (client == null) return;
      final titles = await _newestTitles(client);
      if (!mounted || load < _shownLoad) return;
      // Pleya Server answers a request that failed with an empty page, so an
      // empty answer is no reason to take a filled row away.
      if (titles.isEmpty && (_groups?.isNotEmpty ?? false)) return;
      _shownLoad = load;
      setState(() => _groups = [for (final item in titles) _singleSourceGroup(item)]);
    } catch (e) {
      appLogger.d('MobileLibrariesScreen: recently-added fetch failed for ${widget.library.globalKey}: $e');
    }
  }

  Future<List<MediaItem>> _newestTitles(MediaServerClient client) async {
    final titles = <MediaItem>[];
    var offset = 0;
    for (var i = 0; i < _maxPages && titles.length < _cardLimit; i++) {
      final page = await client.fetchLibraryPagedContent(
        widget.library.id,
        query: LibraryQuery(
          offset: offset,
          limit: _pageSize,
          sort: const LibrarySort(field: 'addedAt', direction: LibrarySortDirection.descending),
        ),
        libraryKind: widget.library.kind,
      );
      titles.addAll(
        page.items.where(
          (item) => item.kind != MediaKind.collection && item.serverId != null && item.serverId!.isNotEmpty,
        ),
      );
      offset += page.items.length;
      if (page.items.isEmpty || offset >= page.totalCount || !mounted) break;
    }
    return titles.take(_cardLimit).toList();
  }

  UnifiedMediaGroup _singleSourceGroup(MediaItem item) {
    final source = UnifiedMediaSource.fromItem(item);
    return UnifiedMediaGroup(
      groupId: source.sourceKey,
      identity: CanonicalMediaIdentity.opaque(),
      sources: [source],
      representativeSourceKey: source.sourceKey,
      watchState: selectRepresentativeWatchState({source.sourceKey: item}),
    );
  }

  Future<void> _openDetails(UnifiedMediaGroup group) async {
    final manager = context.read<MultiServerProvider>().serverManager;
    final health = unifiedServerHealth(
      isOnline: manager.isServerOnline,
      authErrorServerIds: manager.authErrorServerIds,
    );
    await openMobileMediaGroup(
      context,
      group: group,
      intent: UnifiedActivationIntent.details,
      availabilityFor: (source) => unifiedSourceAvailability(source, health),
      coverage: SourceCoverageState.complete({for (final s in group.sources) s.serverId.value}),
    );
  }

  @override
  Widget build(BuildContext context) {
    final groups = _groups;
    if (groups == null || groups.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: MobileMediaRail(
        hub: UnifiedMediaHub(
          hubId: 'library-recent:${widget.library.globalKey}',
          title: t.discover.recentlyAddedIn(library: widget.library.title),
          kind: widget.library.kind == MediaKind.movie ? UnifiedHubKind.movie : UnifiedHubKind.show,
          groups: groups,
        ),
        railIndex: 0,
        onCardTap: _openDetails,
        onViewAll: widget.onOpenLibrary,
      ),
    );
  }
}
