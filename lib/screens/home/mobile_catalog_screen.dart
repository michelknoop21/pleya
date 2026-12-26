/// Alle films / Alle series: the complete, cross-source catalogue behind the
/// landing's "Alle films ›"/"Alle series ›" action (iOS Unified 2026 fase 3,
/// `docs/ios-unified-2026-fase3-plan.md`), against the frozen
/// `03-alle-films.png`.
///
/// One screen for both kinds, the same choice `MobileLandingScreen` and the
/// TV catalogue screen it is modelled on (`tv_unified_catalog_screen.dart`,
/// read via `git show origin/main:...`, it does not exist on this branch)
/// both make: the difference is which [MediaKind] the catalog reads and what
/// the header says, nothing else. It owns presentation and the query it
/// asks for; it owns no source logic: activation goes through
/// `openMobileMediaGroup` (I5, workitem 4), the same coordinator-backed path
/// the rails above it use.
///
/// A push, not a tab state: `06-film-detail.png` shows the northstar's own
/// pushed detail screen still carrying the bottom bar with Films lit, which
/// today's `media_detail_screen.dart` push does not do either. The bar in
/// every northstar mockup is generic device chrome for the reviewer, not a
/// functional requirement, so this is a plain `Navigator.push` like a detail
/// page, not a new IndexedStack state.
library;

import '../../providers/offline_mode_provider.dart';
import 'dart:async';
import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import '../../automation/automation_ids.dart';
import '../../automation/automation_node.dart';
import '../../automation/automation_screen.dart';
import '../../i18n/strings.g.dart';
import '../../media/ids.dart';
import '../../media/media_kind.dart';
import '../../media/unified/source_availability.dart';
import '../../media/unified/source_coverage_state.dart';
import '../../media/unified/unified_media_group.dart';
import '../../media/unified/unified_media_source.dart';
import '../../media/unified/unified_route_context.dart';
import '../../providers/multi_server_provider.dart';
import '../../providers/unified_catalog_provider.dart';
import '../../providers/unified_catalogs.dart';
import '../../providers/watch_state_store.dart';
import '../../screens/tv/tv_unified_activation.dart';
import '../../services/unified_catalog/mobile_media_source_picker_route.dart';
import '../../services/unified_catalog/unified_artwork_prefetcher.dart';
import '../../services/unified_catalog/unified_catalog_snapshot.dart';
import 'mobile_catalog_widgets.dart';
import '../../media/library_menu_definition.dart';
import '../../services/unified_catalog/catalog_visit.dart';
import '../../services/unified_catalog/library_menu_support.dart';
import '../../services/unified_catalog/source_cursor.dart';
import '../../services/unified_catalog/unified_catalog_filters.dart';
import '../../services/unified_catalog/unified_catalog_query_store.dart';
import '../../services/unified_catalog/unified_catalog_query.dart';
import '../../theme/mono_tokens.dart';
import '../../utils/formatters.dart';
import '../../utils/global_key_utils.dart';
import '../../utils/home_custom_row_labels.dart' show unifiedWatchFilterLabel;
import '../../utils/language_codes.dart';
import '../../widgets/app_icon.dart';
import '../../utils/platform_detector.dart';
import '../../widgets/focusable_filter_chip.dart';
import '../../widgets/media_card_grid_layout.dart';
import '../../widgets/mobile/mobile_catalog_filters_sheet.dart';
import '../../widgets/mobile/mobile_catalog_sort_sheet.dart';
import '../../widgets/mobile/mobile_dense_title_row.dart';
import '../../widgets/mobile/mobile_media_card.dart';
import '../../widgets/mobile/mobile_media_rail.dart' show mobileRailGutter, mobileRailInset;
import '../../widgets/mobile/mobile_refresh_scope.dart';
import '../../widgets/mobile/mobile_unified_context_menu.dart';
import '../../widgets/overlay_sheet.dart';
import '../../widgets/scroll_crown/scroll_crown.dart';

/// Which catalogue this is. Deliberately its own enum, not [MediaKind]
/// directly: [MobileLandingKind] made the same choice, and this screen needs
/// the same small per-kind vocabulary (title, automation id) that enum
/// already carries.
enum MobileCatalogKind {
  movies,
  series;

  MediaKind get mediaKind => switch (this) {
    MobileCatalogKind.movies => MediaKind.movie,
    MobileCatalogKind.series => MediaKind.show,
  };

  String get screenAutomationId => switch (this) {
    MobileCatalogKind.movies => AutomationIds.screenCatalogMovies,
    MobileCatalogKind.series => AutomationIds.screenCatalogSeries,
  };

  String get automationInstance => name;

  String get title => switch (this) {
    MobileCatalogKind.movies => t.unifiedCatalog.moviesTitle,
    MobileCatalogKind.series => t.unifiedCatalog.seriesTitle,
  };
}

class MobileCatalogScreen extends StatefulWidget {
  const MobileCatalogScreen({
    super.key,
    required this.kind,
    this.onSearchTap,
    this.isTabRoot = false,
    this.debugPrefetcher,
    this.initialFilterOverride,
  });

  final MobileCatalogKind kind;

  /// A filter to open with instead of the stored per-profile one: the viewer's
  /// own Home row, opened for this visit only (HOME-R1, the same as the tvOS
  /// "Alle N" tile). Not written back, and neither is an edit made while
  /// viewing it: see [CatalogVisit].
  final UnifiedCatalogPreferences? initialFilterOverride;

  /// Closes this screen and opens search, the same target the landing's own
  /// header search action reaches. Threaded in from `_TitleRow` rather than
  /// reached directly: Search is a tab on `MainScreen`, which this push
  /// covers (see this file's own doc comment on why a push covers the bar),
  /// so search can only become visible again once this screen is gone.
  final VoidCallback? onSearchTap;

  /// Offline catalogs can be embedded in the root tab instead of pushed.
  final bool isTabRoot;

  /// Test-only seam. When set, this prefetcher is used instead of
  /// constructing the real one, and this widget never disposes it; the
  /// caller that built it owns it. Without this seam a widget test that
  /// scrolls a populated grid triggers the real `precacheImage`, which
  /// dispatches an actual network fetch no test mocks, hanging the test
  /// rather than failing it.
  @visibleForTesting
  final UnifiedArtworkPrefetcher? debugPrefetcher;

  @override
  State<MobileCatalogScreen> createState() => _MobileCatalogScreenState();
}

class _MobileCatalogScreenState extends State<MobileCatalogScreen> {
  late final UnifiedCatalogProvider _catalog;
  final _scrollController = ScrollController();
  bool _headerHidden = false;
  double _headerScrollTravel = 0;
  final _panelKey = GlobalKey();

  /// Below this screen's [OverlaySheetHost], which [context] is not; a pushed
  /// route has no host above it. Stable, unlike a card's context, which the
  /// grid replaces when a refresh arrives.
  BuildContext? _sheetContext;

  /// Height of the translucent top panel (status bar inset, title row, chips
  /// and count line), measured after layout. The grid scrolls under the panel
  /// and carries this much padding on top, so at offset 0 the first row starts
  /// below it.
  double _panelHeight = 0;
  bool _panelMeasured = false;
  UnifiedArtworkPrefetcher? _prefetcher;

  UnifiedCatalogPreferences _preferences = UnifiedCatalogPreferences.defaults;
  bool _preferencesLoaded = false;
  bool _loadMoreScheduled = false;
  double _gridCardWidth = 0;
  double _gridRowExtent = 0;

  @override
  void initState() {
    super.initState();
    _catalog = context.read<UnifiedCatalogs>().forKind(widget.kind.mediaKind);
    _catalog.addListener(_onCatalogChanged);
    _scrollController.addListener(_onScroll);
    unawaited(_restorePreferences());
  }

  @override
  void dispose() {
    _catalog.removeListener(_onCatalogChanged);
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    // A `debugPrefetcher` is owned by whoever built it, not by this widget.
    if (widget.debugPrefetcher == null) _prefetcher?.dispose();
    super.dispose();
  }

  void _onCatalogChanged() {
    if (mounted) {
      setState(() {});
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scrollController.hasClients) _maybeLoadMore(_scrollController.position);
      });
    }
    // See `TvUnifiedCatalogScreen._onCatalogChanged`: a library that joins or
    // leaves changes what can run, and only this screen holds the preferences.
    // Only then, or two screens on one catalog write each other back forever.
    if (mounted && _preferencesLoaded && !setEquals(_knownLibraryKeys, _appliedLibraryKeys)) {
      unawaited(_applyQuery());
    }
  }

  Set<String> get _knownServerIds => {for (final library in _catalog.eligibleLibraries) library.serverId.value};

  Set<String> get _knownLibraryKeys => {
    for (final library in _catalog.eligibleLibraries) buildGlobalKey(library.serverId, library.libraryId),
  };

  /// Loads the stored setup, prunes sources that no longer exist, then starts
  /// the merge, same order and same reasoning as
  /// `TvUnifiedCatalogScreen._restorePreferences`: the first fetch should
  /// already carry the user's filters instead of loading unfiltered and
  /// replacing it a frame later.
  Future<void> _restorePreferences() async {
    // See `TvUnifiedCatalogScreen._restorePreferences`: never inside a build.
    await Future<void>.value();
    if (!mounted) return;
    final override = widget.initialFilterOverride;
    final stored = override ?? await UnifiedCatalogQueryStore.read(widget.kind.mediaKind);
    if (!mounted) return;
    // CAT20: pruned against the server registry, not just the libraries bound
    // right now, so a server that has merely not finished connecting is not
    // mistaken for one that is gone (see [pruneStoredSourceFilter]).
    final pruning = pruneStoredSourceFilter(
      stored: stored,
      boundServerIds: _knownServerIds,
      boundLibraryKeys: _knownLibraryKeys,
      registeredServerIds: context.read<MultiServerProvider>().expectedServerIds.toSet(),
    );
    final pruned = pruning.preferences;
    _preferences = pruned;
    // What a visit clears back to: the filter it opened on as it stands now,
    // without a library or server that has gone since the row was made.
    if (override != null) _visitEntry = pruned;
    // A stored HDR or Director only runs once the servers have named it: with
    // no answer from an earlier opening, wait for this one, briefly, so the
    // first merge is the filtered one.
    final answered = _refreshMenuSupport(_catalog.eligibleLibraries.where(pruned.filters.selects).toList());
    if (_menuSupport == null && _needsMenuSupport(pruned.filters)) {
      await answered.timeout(const Duration(seconds: 3), onTimeout: () {});
      if (!mounted) return;
    }
    // Titles added while this page was closed take their place now, before
    // the grid is built; see `TvUnifiedCatalogScreen._restorePreferences`.
    if (_runsWantedQuery) {
      if (_catalog.isStale) {
        await _catalog.refreshIfStale().timeout(const Duration(seconds: 3), onTimeout: () {});
        if (!mounted) return;
      }
      _catalog.applyPendingOrder();
    }
    setState(() {
      _preferences = pruned;
      _preferencesLoaded = true;
    });
    if (override == null && pruning.shouldPersist) {
      unawaited(UnifiedCatalogQueryStore.write(widget.kind.mediaKind, pruned));
    }
    await _applyQuery(startIfNeeded: true);
  }

  UnifiedFilterCapabilities get _capabilities => unifiedFilterCapabilitiesFor(
    _catalog.participatingLibraries.map((l) => l.backend),
    kind: widget.kind.mediaKind,
  ).narrowedTo(_menuSupport);

  /// What the Plex libraries behind this page listed, and for which set: the
  /// same correction the TV catalog applies, so both offer the same menu.
  LibraryMenuSupport? _menuSupport;
  String? _menuSupportFor;

  /// The answer still on its way, which a sheet waits for before it opens:
  /// a sheet cannot be handed new capabilities once it is up.
  Future<void>? _menuSupportLoad;

  /// The last answer per kind and set of libraries, for as long as the app
  /// runs. This page is a pushed route, so without it every opening would run
  /// a stored HDR or Director unfiltered until the servers had answered again.
  static final Map<String, LibraryMenuSupport?> _menuSupportKnown = {};

  String _menuSupportKey(Iterable<CatalogLibrary> libraries) =>
      '${widget.kind.mediaKind.id}:${([for (final l in libraries) buildGlobalKey(l.serverId, l.libraryId)]..sort()).join('|')}';

  /// Whether the stored choice needs the servers' answer to run at all.
  bool _needsMenuSupport(UnifiedCatalogFilterSelection filters) =>
      filters.mediaFilter != null || filters.extraFilter != null || filters.serverFilters.isNotEmpty;

  Future<void> _refreshMenuSupport(List<CatalogLibrary> libraries) {
    final key = _menuSupportKey(libraries);
    if (key == _menuSupportFor) return _menuSupportLoad ?? Future<void>.value();
    _menuSupportFor = key;
    if (_menuSupportKnown.containsKey(key)) _menuSupport = _menuSupportKnown[key];
    return _menuSupportLoad = _loadMenuSupport(key, libraries);
  }

  Future<void> _loadMenuSupport(String key, List<CatalogLibrary> libraries) async {
    final manager = context.read<MultiServerProvider>().serverManager;
    final support = await loadLibraryMenuSupport(
      libraries: libraries,
      kind: widget.kind.mediaKind,
      clientFor: manager.getClient,
    );
    _menuSupportKnown[key] = support;
    if (!mounted || key != _menuSupportFor) return;
    // Only an answer that changes what this page asks for restarts the merge:
    // two pages on one catalog would otherwise take turns putting their own
    // query back.
    final before = _wantedQuery(_preferences.filters);
    setState(() => _menuSupport = support);
    // Before the stored setup is in, [_restorePreferences] starts the merge.
    if (_preferencesLoaded && _wantedQuery(_preferences.filters) != before) await _applyQuery();
  }

  UnifiedCatalogFilterSelection get _effectiveFilters => _preferences.filters.constrainedTo(_capabilities);

  /// The eligible libraries the last [_applyQuery] ran against.
  Set<String> _appliedLibraryKeys = const {};

  Future<void> _applyQuery({bool startIfNeeded = false}) {
    _appliedLibraryKeys = _knownLibraryKeys;
    final selection = _preferences.filters;
    unawaited(_refreshMenuSupport(_catalog.eligibleLibraries.where(selection.selects).toList()));
    final query = _wantedQuery(selection);
    final alreadyRunning = !startIfNeeded || _catalog.hasStarted;
    if (alreadyRunning && query == _catalog.query && !_restrictionChanged(selection)) {
      return Future<void>.value();
    }
    return _catalog.setQuery(query, librarySelector: selection.restrictsSources ? selection.selects : null);
  }

  UnifiedCatalogQuery _wantedQuery(UnifiedCatalogFilterSelection selection) {
    final participating = _catalog.eligibleLibraries.where(selection.selects);
    final capabilities = unifiedFilterCapabilitiesFor(
      participating.map((l) => l.backend),
      kind: widget.kind.mediaKind,
    ).narrowedTo(_menuSupport);
    return buildUnifiedCatalogQuery(kind: widget.kind.mediaKind, preferences: _preferences, capabilities: capabilities);
  }

  /// Whether the running merge already answers the current preferences, so
  /// [_applyQuery] keeps it instead of starting a new one.
  bool get _runsWantedQuery {
    final selection = _preferences.filters;
    return _catalog.hasStarted && _wantedQuery(selection) == _catalog.query && !_restrictionChanged(selection);
  }

  bool _restrictionChanged(UnifiedCatalogFilterSelection selection) {
    final wouldParticipate = {
      for (final library in _catalog.eligibleLibraries.where(selection.selects))
        buildGlobalKey(library.serverId, library.libraryId),
    };
    final participating = {
      for (final library in _catalog.participatingLibraries) buildGlobalKey(library.serverId, library.libraryId),
    };
    return wouldParticipate.length != participating.length || !wouldParticipate.containsAll(participating);
  }

  /// The pruned [initialFilterOverride], once the preferences are restored.
  UnifiedCatalogPreferences? _visitEntry;

  CatalogVisit get _visit => CatalogVisit(_visitEntry ?? widget.initialFilterOverride);

  Future<void> _updatePreferences(UnifiedCatalogPreferences chosen) async {
    final next = _visit.resolve(chosen);
    if (next == _preferences) return;
    setState(() => _preferences = next);
    if (_visit.persists) {
      unawaited(UnifiedCatalogQueryStore.write(widget.kind.mediaKind, next));
    }
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    await _applyQuery();
  }

  /// [sheetContext] must sit *below* this screen's [OverlaySheetHost], so it
  /// cannot be the state's own `context`: the host is built inside [build],
  /// which makes it a descendant of that context and invisible to
  /// `OverlaySheetController.of`, which only looks upward. See the note on the
  /// host in [build] (CAT9).
  Future<void> _openSort(BuildContext sheetContext) async {
    await _menuSupportAnswered();
    if (!mounted || !sheetContext.mounted) return;
    final result = await showMobileCatalogSortSheet(
      sheetContext,
      current: _preferences.effectiveSort(_capabilities),
      capabilities: _capabilities,
    );
    if (result == null || !mounted) return;
    await _updatePreferences(_preferences.copyWith(sort: result));
  }

  /// Waits, briefly, for the servers to say what they list.
  Future<void> _menuSupportAnswered() async {
    final load = _menuSupportLoad;
    if (load != null) await load.timeout(const Duration(seconds: 3), onTimeout: () {});
  }

  Future<void> _openFilters(BuildContext sheetContext, {required MobileCatalogFilterSection initialSection}) async {
    await _menuSupportAnswered();
    if (!mounted || !sheetContext.mounted) return;
    final result = await showMobileCatalogFiltersSheet(
      sheetContext,
      selection: _preferences.filters,
      capabilities: _capabilities,
      libraries: _catalog.eligibleLibraries,
      clientFor: (serverId) => context.read<MultiServerProvider>().serverManager.getClient(ServerId(serverId)),
      initialSection: initialSection,
    );
    if (result == null || !mounted) return;
    await _updatePreferences(_preferences.copyWith(filters: result));
  }

  /// Live, not the stamped [UnifiedMediaSource.availability]: a freshly
  /// projected group's sources default to [SourceAvailability.unknown], and
  /// reading that would send every activation through the picker's
  /// no-usable-source path regardless of whether the server is actually up.
  SourceAvailability Function(UnifiedMediaSource source) get _availabilityFor {
    final manager = context.read<MultiServerProvider>().serverManager;
    final health = unifiedServerHealth(
      isOnline: manager.isServerOnline,
      authErrorServerIds: manager.authErrorServerIds,
    );
    return (source) => unifiedSourceAvailability(source, health);
  }

  Future<void> _openDetails(UnifiedMediaGroup group) => openMobileMediaGroup(
    context,
    group: group,
    intent: UnifiedActivationIntent.details,
    availabilityFor: _availabilityFor,
    pickerContext: _sheetContext,
    coverage: SourceCoverageState.complete({for (final s in group.sources) s.serverId.value}),
  );

  Future<void> _openQuickMenu(BuildContext cardContext, UnifiedMediaGroup group) => openMobileUnifiedQuickMenuAt(
    context,
    anchorContext: cardContext,
    group: group,
    availabilityFor: _availabilityFor,
    onChanged: () => unawaited(_catalog.refreshInPlace()),
    onDeleted: (source) {
      if (!_catalog.removeDeletedSource(source.sourceKey)) unawaited(_catalog.refreshInPlace());
    },
  );

  /// "All sources" until something is excluded, then how many are left:
  /// same rule `TvUnifiedCatalogScreen._sourcesLabel` uses.
  String _sourcesLabel(UnifiedCatalogFilterSelection filters) {
    if (!filters.restrictsSources) return t.unifiedCatalog.allSources;
    final count = _catalog.participatingLibraries.map((l) => l.serverId.value).toSet().length;
    return formatSourceCount(count);
  }

  /// The right-hand half of the count row: what is actively narrowing the
  /// result, or nothing at all. Every item filter, not the sources:
  /// server/library restriction already shows on the sources chip, and
  /// repeating it here would say the same thing twice.
  String? _filterSummary(UnifiedCatalogFilterSelection filters) {
    final parts = <String>[];
    if (filters.watchState != UnifiedWatchFilter.all) parts.add(unifiedWatchFilterLabel(filters.watchState));
    if (filters.genres.isNotEmpty) parts.add((filters.genres.toList()..sort()).join(', '));
    if (filters.audioLanguages.isNotEmpty) {
      final languages = filters.audioLanguages.map((code) => languageDisplayName(code) ?? code).toList()..sort();
      parts.add(languages.join(', '));
    }
    if (filters.years.isNotEmpty) {
      final years = filters.years.toList()..sort();
      parts.add(years.length == 1 ? '${years.first}' : '${years.first}-${years.last}');
    }
    if (filters.decades.isNotEmpty) {
      parts.add([for (final decade in filters.decades.toList()..sort()) '${decade}s'].join(', '));
    }
    if (filters.officialRatings.isNotEmpty) parts.add(contentRatingLabels(filters.officialRatings).join(', '));
    // The choices the phone shares with the TV side panel since F1, worded as
    // its tags word them: the category's name, since on Plex its values are ids.
    final capabilities = _capabilities;
    if (filters.mediaFilter case final media?) parts.add(libraryQuickFilterLabel(media));
    if (filters.extraFilter case final key?) {
      parts.add(capabilities.extraFilters.where((e) => e.key == key).map((e) => e.label).firstOrNull ?? key);
    }
    for (final key in filters.serverFilters.keys.toList()..sort()) {
      parts.add(capabilities.serverCategories.where((c) => c.key == key).map((c) => c.label).firstOrNull ?? key);
    }
    return parts.isEmpty ? null : parts.join(' · ');
  }

  /// Distance the finger has to travel in one direction before the top menu
  /// follows. Keeps a jittery thumb from flickering the header.
  static const double _headerScrollSlop = 12;

  /// Hide the top menu (title row and chips) on scroll down, bring it back on
  /// any scroll up, even mid-list, and always at the very top (A-06, decision
  /// Michel 20 Oct 2026). Overscroll at either end is ignored so a rubber-band
  /// bounce cannot flip it.
  bool _onHeaderScroll(ScrollNotification notification) {
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) return false;
    final metrics = notification.metrics;
    if (metrics.pixels <= 0) {
      _headerScrollTravel = 0;
      _setHeaderHidden(false);
      return false;
    }
    if (notification is! ScrollUpdateNotification) return false;
    if (metrics.pixels > metrics.maxScrollExtent) return false;
    final delta = notification.scrollDelta ?? 0;
    if (delta == 0) return false;
    // The last step of a bottom bounce travels back up without a finger on
    // the screen; it must not reveal the panel.
    if (delta < 0 && notification.dragDetails == null && metrics.pixels >= metrics.maxScrollExtent - 1) return false;
    // A reversal restarts the count, so only a sustained run changes the state.
    if (delta.sign != _headerScrollTravel.sign) _headerScrollTravel = 0;
    _headerScrollTravel += delta;
    if (_headerScrollTravel >= _headerScrollSlop) {
      _setHeaderHidden(true);
    } else if (_headerScrollTravel <= -_headerScrollSlop) {
      _setHeaderHidden(false);
    }
    return false;
  }

  /// Content that stops overflowing (source change, refresh, rotation to a
  /// larger viewport) leaves nothing to scroll back with, so the panel returns.
  void _onHeaderMetrics(ScrollMetrics metrics) {
    if (metrics.axis != Axis.vertical) return;
    if (metrics.pixels <= 0 || metrics.maxScrollExtent <= 0) {
      _headerScrollTravel = 0;
      _setHeaderHidden(false);
    }
  }

  void _setHeaderHidden(bool hidden) {
    if (_headerHidden == hidden || !mounted) return;
    setState(() => _headerHidden = hidden);
  }

  // Loading notifies this screen synchronously. Start only after layout,
  // coalescing scroll/metrics notifications into one bounded page request.
  void _scheduleLoadMore() {
    if (_loadMoreScheduled || _catalog.isLoadingMore || !_catalog.snapshot.hasMore) return;
    _loadMoreScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadMoreScheduled = false;
      if (!mounted || _catalog.isInitialLoading || _catalog.isLoadingMore || !_catalog.snapshot.hasMore) return;
      if (!_scrollController.hasClients || _catalog.snapshot.failedLibraryIds.isNotEmpty) return;
      final metrics = _scrollController.position;
      if (!_needsMore(metrics)) return;
      unawaited(_catalog.loadMore());
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _maybeLoadMore(ScrollMetrics metrics) {
    // Keep two viewports ahead, not the entire library. Failed pages wait for
    // an explicit retry so a stationary viewport cannot hammer a dead server.
    if (metrics.axis != Axis.vertical ||
        _catalog.isInitialLoading ||
        _catalog.snapshot.groups.isEmpty ||
        _catalog.snapshot.failedLibraryIds.isNotEmpty)
      return;
    if (_needsMore(metrics)) _scheduleLoadMore();
  }

  bool _needsMore(ScrollMetrics metrics) {
    if (_gridRowExtent <= 0) return false;
    // The sliver's estimated max extent may still describe the previous page.
    // Use the actual row geometry and current item count to bound the buffer.
    final loadedExtent = (_catalog.snapshot.groups.length / 3).ceil() * _gridRowExtent + _panelHeight + 8;
    return loadedExtent - metrics.pixels <= metrics.viewportDimension * 3;
  }

  void _onScroll() {
    if (_scrollController.hasClients) _maybeLoadMore(_scrollController.position);
    final prefetcher = _prefetcher;
    if (prefetcher == null || !_scrollController.hasClients) return;
    final groups = _catalog.snapshot.groups;
    if (groups.isEmpty) return;
    final metrics = _scrollController.position;
    final columns = 3;
    final cardWidth = _gridCardWidth;
    final rowExtent = _gridRowExtent;
    if (cardWidth <= 0 || rowExtent <= 0) return;
    final firstRow = (metrics.pixels / rowExtent).floor().clamp(0, 1 << 30);
    final visibleRows = (metrics.viewportDimension / rowExtent).ceil() + 1;
    final firstIndex = firstRow * columns;
    final lastIndex = ((firstRow + visibleRows) * columns - 1).clamp(0, groups.length - 1);
    prefetcher.prefetchAround(
      groups: groups,
      firstVisibleIndex: firstIndex,
      lastVisibleIndex: lastIndex,
      posterSize: Size(cardWidth, cardWidth / (2 / 3)),
      context: context,
    );
  }

  double _cardWidth(double viewportWidth) => (viewportWidth - mobileRailInset * 2 - mobileRailGutter * 2) / 3;

  @override
  Widget build(BuildContext context) {
    _prefetcher ??=
        widget.debugPrefetcher ??
        UnifiedArtworkPrefetcher(
          clientFor: (serverId) => context.read<MultiServerProvider>().serverManager.getClient(ServerId(serverId)),
        );
    final filters = _effectiveFilters;
    return AutomationScreen(
      id: widget.kind.screenAutomationId,
      readiness: () => !_preferencesLoaded || (_catalog.isInitialLoading && _catalog.snapshot.groups.isEmpty)
          ? const AutomationReadiness.loading('catalog')
          : const AutomationReadiness.ready(),
      // This screen carries its own host, the way every other pushed screen
      // does (hub detail, media detail, the Seerr detail). It is pushed by
      // `MobileLandingScreen._TitleRow` with `Navigator.of(context).push`,
      // which resolves to the profile navigator *above* `MainScreen` — and
      // `MainScreen.build` is what installs the host. The pushed route is
      // therefore a sibling of the host's owner, never a descendant, so
      // `OverlaySheetController.of` found nothing and all three chips were
      // dead: an assert in debug, a swallowed `scope!` in release (CAT9).
      child: OverlaySheetHost(
        // Mirrors the Seerr detail screen: keeps the iOS interactive
        // swipe-back, and a system back with a sheet open closes the sheet.
        canPop: PlatformDetector.isHandheldIOS(context),
        // `pop`, never `maybePop`: this callback *is* what the host's PopScope
        // runs when it refused the pop, so asking to pop again lands straight
        // back here. That loop hangs the route (it hung
        // `mobile_landing_screen_test`'s search-pops-back test outright).
        onSystemBack: () {
          final navigator = Navigator.of(context);
          if (mounted && navigator.canPop()) navigator.pop();
        },
        child: Builder(
          // Below the host, so the chips can reach it.
          builder: (sheetContext) {
            _sheetContext = sheetContext;
            _schedulePanelMeasure();
            final safe = MediaQuery.paddingOf(context);
            final background = Theme.of(context).scaffoldBackgroundColor;
            return Scaffold(
              // The grid scrolls under the status bar, the top panel and the
              // home indicator; only the panel and two fades sit above it.
              body: Stack(
                children: [
                  // Hidden until the panel is measured, so the grid does not
                  // jump down one frame after it first appears.
                  // Left and right stay clear of a landscape cutout and the
                  // rounded corners, as the SafeArea before the panel did.
                  Positioned.fill(
                    left: safe.left,
                    right: safe.right,
                    child: Opacity(
                      key: const ValueKey('catalog.body'),
                      opacity: _panelMeasured ? 1 : 0,
                      child: _buildBody(filters),
                    ),
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    // Only while a grid is scrolling: an empty or loading body
                    // has nothing to scroll back with, so the panel stays put.
                    child: CatalogTopPanel(
                      collapsed: _headerHidden && _catalog.snapshot.groups.isNotEmpty,
                      background: background,
                      measureKey: _panelKey,
                      child: Padding(
                        padding: EdgeInsets.only(top: safe.top, left: safe.left, right: safe.right),
                        child: Column(
                          children: [
                            _buildHeader(),
                            _buildChips(sheetContext, filters),
                            if (context.watch<OfflineModeProvider?>()?.isOffline ?? false)
                              Padding(
                                padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                                child: Text(t.localLibrary.offline),
                              ),
                            _buildFilterSummary(filters),
                            const SizedBox(height: 6),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // Status bar zone: stays when the panel is gone, so the
                  // clock and Dynamic Island keep a readable backdrop.
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: safe.top + 12,
                    child: CatalogEdgeFade(color: background, fromTop: true),
                  ),
                  // Home indicator zone.
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    height: safe.bottom + 16,
                    child: CatalogEdgeFade(color: background, fromTop: false),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  void _schedulePanelMeasure() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final box = _panelKey.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.hasSize) return;
      if (_panelMeasured && (box.size.height - _panelHeight).abs() < 0.5) return;
      setState(() {
        _panelHeight = box.size.height;
        _panelMeasured = true;
      });
    });
  }

  Widget _buildHeader() {
    return AutomationNode(
      id: AutomationIds.catalogHeader,
      instance: widget.kind.automationInstance,
      role: 'region',
      // Dense Library (variant 3): the count sits next to the title instead
      // of on a line of its own.
      child: MobileDenseTitleRow(
        title: widget.kind.title,
        count: _catalog.snapshot.isComplete
            ? (_catalog.snapshot.groups.length == 1
                  ? t.unifiedCatalog.oneTitle
                  : t.unifiedCatalog.titleCount(count: _catalog.snapshot.groups.length))
            : null,
        countAutomationId: AutomationIds.catalogCount,
        automationInstance: widget.kind.automationInstance,
        onBack: () => Navigator.of(context).maybePop(),
        actions: [
          AutomationNode(
            id: AutomationIds.catalogHeaderSearch,
            instance: widget.kind.automationInstance,
            role: 'button',
            child: IconButton(
              onPressed: () {
                if (!widget.isTabRoot) Navigator.of(context).maybePop();
                widget.onSearchTap?.call();
              },
              icon: const AppIcon(Symbols.search_rounded),
              tooltip: t.common.search,
            ),
          ),
        ],
      ),
    );
  }

  /// Sources, Filters and Sort use the same compact line for Movies and Series.
  /// Long labels scroll as a group instead of making one catalogue two rows
  /// high while the other stays one row high.
  Widget _buildChips(BuildContext sheetContext, UnifiedCatalogFilterSelection filters) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: mobileRailInset),
      child: Row(
        children: [
          AutomationNode(
            id: AutomationIds.catalogChipSources,
            instance: widget.kind.automationInstance,
            role: 'button',
            child: FocusableFilterChip(
              variant: FilterChipVariant.toolbar,
              icon: Symbols.dns_rounded,
              label: _sourcesLabel(filters),
              onPressed: () => _openFilters(sheetContext, initialSection: MobileCatalogFilterSection.servers),
            ),
          ),
          const SizedBox(width: 8),
          AutomationNode(
            id: AutomationIds.catalogChipFilters,
            instance: widget.kind.automationInstance,
            role: 'button',
            child: FocusableFilterChip(
              variant: FilterChipVariant.toolbar,
              icon: Symbols.filter_list_rounded,
              label: t.unifiedCatalog.filters.title,
              badgeCount: filters.activeCount,
              onPressed: () => _openFilters(sheetContext, initialSection: MobileCatalogFilterSection.status),
            ),
          ),
          const SizedBox(width: 8),
          AutomationNode(
            id: AutomationIds.catalogChipSort,
            instance: widget.kind.automationInstance,
            role: 'button',
            child: FocusableFilterChip(
              variant: FilterChipVariant.toolbar,
              icon: Symbols.swap_vert_rounded,
              label: mobileCatalogSortLabel(_preferences.effectiveSort(_capabilities)),
              onPressed: () => _openSort(sheetContext),
            ),
          ),
        ],
      ),
    );
  }

  /// What is narrowing the result, on a line of its own only while something
  /// does: an unfiltered catalogue spends no height on it.
  Widget _buildFilterSummary(UnifiedCatalogFilterSelection filters) {
    final summary = _filterSummary(filters);
    if (summary == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(mobileRailInset, 6, mobileRailInset, 0),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          summary,
          key: const ValueKey('catalog.filterSummary'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 13, color: tokens(context).textMuted),
        ),
      ),
    );
  }

  Widget _buildBody(UnifiedCatalogFilterSelection filters) {
    final snapshot = _catalog.snapshot;

    if (!_preferencesLoaded || (_catalog.isInitialLoading && snapshot.groups.isEmpty)) {
      return Padding(
        padding: EdgeInsets.only(top: _panelHeight),
        // The body sits between the left and right safe edges; size to it.
        child: LayoutBuilder(
          builder: (context, constraints) => CatalogSkeletonGrid(cardWidth: _cardWidth(constraints.maxWidth)),
        ),
      );
    }

    if (snapshot.groups.isEmpty) {
      return Padding(
        padding: EdgeInsets.only(top: _panelHeight),
        child: _buildEmptyState(filters, snapshot),
      );
    }
    return _buildGrid(filters, snapshot);
  }

  Widget _buildEmptyState(UnifiedCatalogFilterSelection filters, UnifiedCatalogSnapshot snapshot) {
    if (snapshot.initialLoadFailed || _catalog.loadFailed) {
      return CatalogEmptyState(
        title: t.unifiedCatalog.states.errorTitle,
        body: t.unifiedCatalog.states.errorBody,
        actionLabel: t.common.retry,
        onAction: _catalog.refresh,
      );
    }
    if (!filters.isEmpty && _visit.canClear(_preferences.filters)) {
      return CatalogEmptyState(
        title: t.unifiedCatalog.states.filterEmptyTitle,
        body: t.unifiedCatalog.states.filterEmptyBody,
        actionLabel: t.unifiedCatalog.states.clearFilters,
        onAction: () => _updatePreferences(_preferences.copyWith(filters: UnifiedCatalogFilterSelection.empty)),
      );
    }
    return CatalogEmptyState(title: t.unifiedCatalog.states.emptyTitle, body: t.unifiedCatalog.states.emptyBody);
  }

  Widget _buildGrid(UnifiedCatalogFilterSelection filters, UnifiedCatalogSnapshot snapshot) {
    return MobileRefreshScope(
      onRefresh: _catalog.refresh,
      // The panel overlays the grid, so the spinner starts below it.
      edgeOffset: _panelHeight,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final cardWidth = _cardWidth(constraints.maxWidth);
          final cardHeight = cardWidth / (2 / 3) + MediaCardGridLayout.textExtentFor(context);
          _gridCardWidth = cardWidth;
          _gridRowExtent = cardHeight + mobileRailGutter;
          return NotificationListener<ScrollMetricsNotification>(
            onNotification: (notification) {
              _onHeaderMetrics(notification.metrics);
              _maybeLoadMore(notification.metrics);
              return false;
            },
            child: NotificationListener<ScrollNotification>(
              onNotification: (notification) {
                _onScroll();
                return _onHeaderScroll(notification);
              },
              child: ScrollCrown(
                child: CustomScrollView(
                  controller: _scrollController,
                  slivers: [
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(mobileRailInset, _panelHeight + 8, mobileRailInset, 0),
                      sliver: AutomationNode(
                        id: AutomationIds.catalogGrid,
                        instance: widget.kind.automationInstance,
                        role: 'grid',
                        state: () => {'count': snapshot.groups.length, 'complete': !snapshot.hasMore},
                        child: SliverGrid(
                          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            mainAxisSpacing: mobileRailGutter,
                            crossAxisSpacing: mobileRailGutter,
                            childAspectRatio: cardWidth / cardHeight,
                          ),
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              final group = snapshot.groups[index];
                              return AutomationNode(
                                key: ValueKey((group.groupId, group.sources.first.sourceKey)),
                                id: AutomationIds.catalogGridItem,
                                instance: '${widget.kind.automationInstance}.$index',
                                role: 'grid.item',
                                // One card per title with every source under it
                                // is what unified promises; Verify reads it here.
                                state: () => {
                                  'title': group.representativeSource.item.title,
                                  'sources': group.sources.length,
                                },
                                child: Builder(
                                  builder: (cardContext) {
                                    final fresh = cardContext.withFreshWatchStateGroup(group);
                                    return MobileMediaCard(
                                      group: fresh,
                                      shape: MobileCardShape.portrait,
                                      width: cardWidth,
                                      onTap: () => _openDetails(fresh),
                                      onLongPress: () => unawaited(_openQuickMenu(cardContext, fresh)),
                                    );
                                  },
                                ),
                              );
                            },
                            childCount: snapshot.groups.length,
                            findChildIndexCallback: (key) {
                              // Ambiguous editions can share a groupId. The first concrete
                              // membership distinguishes those cards and survives appends.
                              final index = snapshot.groups.indexWhere(
                                (group) => ValueKey((group.groupId, group.sources.first.sourceKey)) == key,
                              );
                              return index < 0 ? null : index;
                            },
                          ),
                        ),
                      ),
                    ),
                    if (snapshot.hasMore)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Center(
                            child: snapshot.failedLibraryIds.isNotEmpty && !_catalog.isLoadingMore
                                ? TextButton(
                                    onPressed: () => unawaited(_catalog.loadMore()),
                                    child: Text(t.common.retry),
                                  )
                                : Text(
                                    t.unifiedCatalog.loadingMore,
                                    style: TextStyle(color: tokens(context).textMuted),
                                  ),
                          ),
                        ),
                      ),
                    SliverToBoxAdapter(child: SizedBox(height: MediaQuery.paddingOf(context).bottom + 16)),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
