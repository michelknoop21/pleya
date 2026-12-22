/// The Films and Series page, in one widget (hoofdstuk 10 of
/// docs/tvos-unified-experience.md).
///
/// One screen for both catalogs, because they differ in exactly two things a
/// parameter can carry: which [MediaKind] they browse and what the heading
/// says. Everything else (the controls rail, the grid, paging, the four
/// content states, activation, persisted preferences — is identical by
/// contract, and two copies of it would drift within a phase.
///
/// ## What this screen decides, and what it deliberately does not
///
/// It owns presentation, focus traversal and the query it asks for. It owns
/// **no** source logic: pressing Select hands the whole [UnifiedMediaGroup] to
/// `activateUnifiedMediaGroup`, which is the one place hoofdstuk 4.4 allows a
/// concrete `serverId:itemId` to be chosen. There is no representative-source
/// shortcut here, no ranking, and no second picker.
///
/// It also owns no merge logic. `UnifiedCatalogProvider` is handed in already
/// built and profile-scoped (see `UnifiedCatalogs`), so switching between the
/// two pages returns to a live merge with its pages and its scroll position
/// intact rather than restarting one.
///
/// ## Where the remote can go (hoofdstuk 7.4, rewritten by CAT5)
///
/// Until 4 September 2026 the traversal was topnav → three header actions →
/// grid, and back up. [DEC-093](../../../docs/DECISIONS.md#dec-093) moved those
/// actions into a rail left of the grid, and the shape is now:
///
/// ```
///            topnav
///              │ DOWN            UP │
///              ▼                    │
///   rail ◀── LEFT ── grid ──────────┘
///        ── RIGHT/Menu ──▶
/// ```
///
/// Two consequences worth stating, because both were load-bearing before:
///
/// * **DOWN out of the topnav lands on a card**, not on a control. That is what
///   CAT4 spent a whole finding forbidding, but CAT4 was about a *header* the
///   viewer could no longer reach; with the controls one LEFT away from column
///   0 there is nothing left to be cut off from, and landing on the content is
///   the honest answer. `_focusEntry` is where that happens, and it waits for
///   the grid rather than assuming it is there.
/// * **UP from the first grid row goes straight to the topnav.** There is no
///   header row in between any more, so 7.4's "Up vanaf de eerste gridrij gaat
///   naar de dichtstbijzijnde headeractie" has nothing to land on.
///
/// The rail is never a dead end for UP: it closes the rail and reaches for the
/// topnav, and RIGHT and Menu close it and put the remote back on the card it
/// came from. LEFT does nothing — the rail is the leftmost content on the
/// page, and CAT19 found that letting it fall through to the topnav let a
/// filter session wander off to a different catalog on the next LEFT press.
library;

import '../../services/unified_catalog/unified_management_menu.dart';

import 'dart:async';

import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../automation/automation_ids.dart';
import '../../automation/automation_node.dart';
import '../../i18n/strings.g.dart';
import '../../media/ids.dart';
import '../../media/library_query.dart';
import '../../media/media_backend.dart';
import '../../media/media_kind.dart';
import '../../media/unified/unified_media_group.dart';
import '../../media/unified/unified_media_source.dart';
import '../../media/unified/unified_route_context.dart';
import '../../mixins/refreshable.dart';
import '../../navigation/main_screen_scope.dart';
import '../../navigation/tv/tv_navigation_coordinator.dart';
import '../../navigation/tv/tv_top_nav_scroll_away.dart';
import 'tv_root_shell.dart';
import '../../profiles/active_profile_provider.dart';
import '../../providers/hidden_libraries_provider.dart';
import '../../providers/multi_server_provider.dart';
import '../../providers/offline_mode_provider.dart';
import '../../providers/unified_catalog_provider.dart';
import '../../services/api_cache.dart';
import '../../services/settings_service.dart';
import '../../services/unified_catalog/source_resolver.dart';
import '../../services/unified_catalog/catalog_visit.dart';
import '../../services/unified_catalog/unified_catalog_filters.dart';
import '../../services/unified_catalog/unified_catalog_query.dart';
import '../../services/unified_catalog/unified_catalog_query_store.dart';
import '../../theme/mono_tokens.dart';
import '../../utils/formatters.dart';
import '../../utils/global_key_utils.dart';
import '../../utils/layout_constants.dart';
import '../../widgets/tv/tv_catalog_empty_state.dart';
import '../../widgets/tv/tv_catalog_filter_panel.dart';
import '../../widgets/tv/tv_catalog_filter_rail.dart';
import '../../widgets/tv/tv_catalog_header_bar.dart';
import '../../widgets/tv/tv_catalog_jump_index.dart';
import '../../widgets/tv/tv_catalog_row_alignment.dart';
import '../../widgets/tv/tv_catalog_rail_scaffold.dart';
import '../../widgets/tv/tv_catalog_selection_tags.dart';
import '../../widgets/tv/tv_catalog_side_panel.dart';
import '../../widgets/tv/tv_catalog_skeleton_grid.dart';
import '../../services/unified_catalog/library_menu_support.dart';
import '../../services/unified_catalog/source_cursor.dart' show CatalogLibrary;
import '../../widgets/tv/tv_catalog_sort_panel.dart';
import '../../widgets/tv/tv_scroll_away_page.dart';
import '../../widgets/tv/tv_unified_layout.dart';
import '../../widgets/tv/tv_unified_media_grid.dart';
import 'tv_media_source_picker_route.dart';
import 'tv_unified_activation.dart';
import 'tv_unified_context_actions.dart';
import 'tv_unified_context_menu.dart';

/// How many frames [_TvUnifiedCatalogScreenState._scheduleRestore] waits for a
/// scrollable to exist before giving up.
const int _restoreAttempts = 8;

/// What [TvDestinationFocusMemory.focusedElementId] carries for this screen: a
/// rail that was open when the viewer left the destination is open when they
/// come back.
///
/// It used to carry the last used header action. That memory has no subject any
/// more (DEC-093 has the rail always open on Bronnen), and the field is the
/// only per-destination place this screen has to keep a fact that is neither a
/// card nor a scroll offset.
const String _railOpenToken = 'rail';

class TvUnifiedCatalogScreen extends StatefulWidget {
  const TvUnifiedCatalogScreen({
    super.key,
    required this.catalog,
    required this.title,
    this.onManageServers,
    this.restoreFrom = TvDestinationFocusMemory.empty,
    this.onRemember,
    this.initialFilterOverride,
    this.fullBleed = false,
  });

  /// Built and owned by `UnifiedCatalogs` in the profile subtree, never here:
  /// a screen-local catalog would restart its merge on every tab switch.
  final UnifiedCatalogProvider catalog;

  final String title;

  /// Hoofdstuk 14.7's "Servers beheren", handed down from the root shell
  /// because only it can change tab.
  final VoidCallback? onManageServers;

  /// Where this page was left last time (hoofdstuk 7.6).
  ///
  /// This screen is the one TV surface that genuinely cannot keep its own
  /// place: on the fase-7 shell it is a `TvNestedRoute`, so switching to
  /// another destination and back builds it again from nothing while every
  /// destination *root* stays mounted in the `IndexedStack`. So the place lives
  /// one level up, in `TvNavigationCoordinator`, and is handed in here.
  ///
  /// Empty on a standalone mount (a golden, a focus test) and on the very first
  /// visit, which is simply "start at the top".
  final TvDestinationFocusMemory restoreFrom;

  /// Reports the place back, so the next mount can be handed it.
  ///
  /// Called on teardown rather than on every scroll notification: the value is
  /// only ever read by the next build of this screen, so writing it once per
  /// visit is enough and a per-frame write would be noise on the hot path.
  final ValueChanged<TvDestinationFocusMemory>? onRemember;

  /// A filter to open with instead of the stored per-profile one (ROW1c,
  /// DEC-100 (2)'s "Alle N" tile): the viewer's own custom row, opened for one
  /// visit only. Not persisted, and not written back even if the stored
  /// preferences needed pruning against known sources — leaving this screen
  /// restores whatever the viewer had set here before (Michel, 6 September
  /// 2026). Since 22 December 2026 (F10) an edit made while viewing the
  /// override is not saved either, and clearing returns to the override: see
  /// [CatalogVisit].
  final UnifiedCatalogPreferences? initialFilterOverride;

  /// A-06c: the page is the grid, six by two on the whole window with the
  /// compact card ([TvCatalogFullBleedLayout]). No heading, and UP from the
  /// first row goes nowhere: the route opens under the collapsible bar and is
  /// left with Menu. Set by the shell's Alle films and Alle series route and by
  /// nothing else, so the screens that reuse this one keep their layout.
  final bool fullBleed;

  @override
  State<TvUnifiedCatalogScreen> createState() => _TvUnifiedCatalogScreenState();
}

class _TvUnifiedCatalogScreenState extends State<TvUnifiedCatalogScreen> implements FocusableTab, TvFocusRestoreHost {
  final _gridKey = GlobalKey<TvUnifiedMediaGridState>();
  final _scrollController = ScrollController();
  final _sourcesFocus = FocusNode(debugLabel: 'TvCatalogRailSources');
  final _filtersFocus = FocusNode(debugLabel: 'TvCatalogRailFilters');
  final _sortFocus = FocusNode(debugLabel: 'TvCatalogRailSort');
  final _clearFocus = FocusNode(debugLabel: 'TvCatalogRailClear');

  /// The one action a state with no grid has (hoofdstuk 29). It is the only
  /// thing left to put the remote on when the rail closes over an empty page.
  final _stateActionFocus = FocusNode(debugLabel: 'TvCatalogStateAction');

  /// The user's stored setup. Kept whole: what is *applied* is this constrained
  /// to the live capabilities, which change with the source restriction.
  UnifiedCatalogPreferences _preferences = UnifiedCatalogPreferences.defaults;
  bool _preferencesLoaded = false;

  /// Whether the controls rail is open (CAT5). Closed is the resting state:
  /// Michel's condition on choosing the rail was "dan moet dit niet altijd in
  /// beeld blijven deze zijbalk".
  bool _railExpanded = false;

  /// Set while the screen still owes someone an entry focus: DOWN out of the
  /// topnav on a catalog whose grid has not been built yet. See [_tryEntryFocus].
  bool _wantsEntryFocus = false;

  /// A choice in the full-bleed panel changed the wall, so the entry focus above
  /// goes to the first card and not to the one the viewer left.
  bool _entryOnFirstCard = false;

  /// One per opening. A closing panel stays in the tree while it slides out, so
  /// reopening within those 240 ms puts two panels side by side, and a shared
  /// key throws Duplicate GlobalKey.
  var _sidePanelKey = GlobalKey<TvCatalogSidePanelState>();

  /// The card the remote is on, by stable `groupId` — mirrored out of the grid
  /// so it can be handed on after the grid itself is gone.
  String? _focusedGroupId;

  /// The scroll offset, mirrored off the controller for the same reason: by the
  /// time [deactivate] runs the viewport may already be detached, and reading
  /// `offset` then throws.
  double _scrollOffset = 0;

  /// The place still to be applied to this mount, cleared once it has been.
  /// Non-null only between [initState] and the first frame that has both the
  /// grid and its viewport, which is at least one frame away: the stored
  /// preferences are read asynchronously and the skeleton stands in until they
  /// land.
  TvDestinationFocusMemory? _pendingRestore;

  SourceAllResolver? _resolver;
  String? _resolverProfileId;

  /// A-06b: whether the remote was last on a grid row below the first. Kept
  /// while the focus is in the rail, so opening the rail moves nothing.
  bool _pastFirstRow = false;

  /// The flag a scroll-away route shares with the shell, or null when this
  /// page is not hosted that way and keeps its heading in place.
  ValueNotifier<bool>? _pageScrolled;

  /// What the last build laid the page out as, so the frame the heading comes
  /// back on can be told apart from one where it simply stays.
  bool _wasExpanded = true;

  @override
  void initState() {
    super.initState();
    widget.catalog.addListener(_onCatalogChanged);
    _scrollController.addListener(_rememberScrollOffset);
    final place = widget.restoreFrom;
    _focusedGroupId = place.groupId;
    _railExpanded = place.focusedElementId == _railOpenToken;
    if (!place.isEmpty) _pendingRestore = place;
    unawaited(_restorePreferences());
  }

  /// Hands the place up before the element goes away.
  ///
  /// `deactivate` rather than `dispose`: it runs while this subtree is still
  /// attached, and it is the one callback guaranteed to run on the teardown a
  /// destination switch causes.
  @override
  void deactivate() {
    widget.onRemember?.call(
      TvDestinationFocusMemory(
        focusedElementId: _railExpanded ? _railOpenToken : null,
        groupId: _focusedGroupId,
        scrollOffset: _scrollOffset,
      ),
    );
    super.deactivate();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final pageScrolled = TvTopNavScrollAwayScope.maybeOf(context)?.pageScrolled;
    if (identical(pageScrolled, _pageScrolled)) return;
    _pageScrolled = pageScrolled;
    // A remount on the same route (a destination switch and back) starts at
    // the top until the remote says otherwise; the route may still carry the
    // previous visit's value.
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncPageScrolled());
  }

  @override
  void dispose() {
    widget.catalog.removeListener(_onCatalogChanged);
    _scrollController.removeListener(_rememberScrollOffset);
    _scrollController.dispose();
    _sourcesFocus.dispose();
    _filtersFocus.dispose();
    _sortFocus.dispose();
    _clearFocus.dispose();
    _stateActionFocus.dispose();
    super.dispose();
  }

  void _onCatalogChanged() {
    if (mounted) setState(() {});
    // A library that joins or leaves restarts the merge on the query it already
    // had, and the provider cannot do better: the preferences live here. What
    // can run follows that set, so the query is derived again, but only then:
    // answering every notification would write this page's query over that of
    // another screen on the same catalog, and that one would answer back.
    if (mounted && _preferencesLoaded && !setEquals(_knownLibraryKeys, _appliedLibraryKeys)) {
      unawaited(_applyQuery());
    }
    _scheduleRestore();
    if (_focusAfterDelete != null) WidgetsBinding.instance.addPostFrameCallback((_) => _landFocusAfterDelete());
    if (_wantsEntryFocus) {
      // After the frame this rebuild produces: the grid's `State` only exists
      // once it has been built, and an entry focus asked for before the first
      // page landed has nothing to land on yet.
      WidgetsBinding.instance.addPostFrameCallback((_) => _tryEntryFocus());
    }
  }

  void _rememberScrollOffset() {
    if (_scrollController.hasClients) _scrollOffset = _scrollController.offset;
  }

  /// Puts the viewer back where they were, once there is something to put them
  /// back on.
  ///
  /// The grid is only built after the stored preferences have loaded *and* the
  /// merge has yielded its first groups, so this cannot run in [initState]; it
  /// is retried on every catalog change until it succeeds, and then never
  /// again. The card itself needs no work here — the grid is handed the same
  /// `groupId` as [TvUnifiedMediaGrid.initialFocusedGroupId], so DOWN out of
  /// the header already lands on it.
  void _scheduleRestore({int attempt = 0}) {
    if (_pendingRestore == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final place = _pendingRestore;
      if (!mounted || place == null) return;
      if (!_scrollController.hasClients) {
        // The grid is not on screen yet — the skeleton is. A handful of frames
        // rather than an open-ended retry: after that the page has settled on
        // an empty or error state, and there is nothing to scroll.
        if (attempt < _restoreAttempts) _scheduleRestore(attempt: attempt + 1);
        return;
      }
      _pendingRestore = null;
      final offset = place.scrollOffset;
      if (offset == null || offset <= 0) return;
      // Clamped: the catalog can come back shorter than it was left.
      final position = _scrollController.position;
      _scrollController.jumpTo(offset.clamp(position.minScrollExtent, position.maxScrollExtent));
    });
  }

  /// Loads the stored setup, prunes sources that no longer exist, and starts
  /// the merge — in that order, so the first fetch already carries the user's
  /// filters instead of loading the unfiltered catalog and replacing it.
  ///
  /// [TvUnifiedCatalogScreen.initialFilterOverride], when set, replaces the
  /// stored read outright rather than being merged with it: an "Alle N" visit
  /// is a specific, complete filter, not an amendment to whatever the viewer
  /// had set here before. The pruning against known sources still runs, in
  /// memory only; nothing here is written back, so leaving the screen loses
  /// nothing the viewer had stored.
  Future<void> _restorePreferences() async {
    // Out of initState first. With an override nothing below waits, and setQuery
    // would notify every listener on this catalog in the middle of a build,
    // another screen among them.
    await Future<void>.value();
    if (!mounted) return;
    final override = widget.initialFilterOverride;
    final stored = override ?? await UnifiedCatalogQueryStore.read(widget.catalog.query.kind);
    if (!mounted) return;
    // Hoofdstuk 10.6: "Een bron/library die niet meer bestaat wordt bij openen
    // automatisch uit de opgeslagen selectie verwijderd." Written back, unlike
    // a capability-suppressed filter, because a key naming a removed server has
    // no row left in the panel to untick it with — except for an override,
    // which has no stored row to begin with.
    //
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
    // Titles added while this page was closed take their place now, before
    // the grid is built, so no card moves under the remote. Only for the
    // merge that stays: a new query reloads anyway. The wait is bounded: a
    // slow server opens the page on the order it already had.
    if (_runsWantedQuery) {
      if (widget.catalog.isStale) {
        await widget.catalog.refreshIfStale().timeout(const Duration(seconds: 3), onTimeout: () {});
        if (!mounted) return;
      }
      // At the top of the page then: the remembered place belongs to the old order.
      if (widget.catalog.applyPendingOrder()) {
        _pendingRestore = null;
        _focusedGroupId = null;
      }
    }
    setState(() {
      _preferences = pruned;
      _preferencesLoaded = true;
    });
    if (_wantsEntryFocus) WidgetsBinding.instance.addPostFrameCallback((_) => _tryEntryFocus());
    if (override == null && pruning.shouldPersist) {
      unawaited(UnifiedCatalogQueryStore.write(widget.catalog.query.kind, pruned));
    }
    _scheduleRestore();
    await _applyQuery(startIfNeeded: true);
  }

  Set<String> get _knownServerIds => {for (final library in widget.catalog.eligibleLibraries) library.serverId.value};

  Set<String> get _knownLibraryKeys => {
    for (final library in widget.catalog.eligibleLibraries) buildGlobalKey(library.serverId, library.libraryId),
  };

  /// What the participating backends can execute right now.
  ///
  /// Read off `participatingLibraries` — after the source restriction — so
  /// excluding the one backend that cannot filter is enough to get genre and
  /// year back, rather than its mere existence disabling them for good.
  UnifiedFilterCapabilities get _capabilities => unifiedFilterCapabilitiesFor(
    widget.catalog.participatingLibraries.map((l) => l.backend),
    kind: widget.catalog.query.kind,
  ).narrowedTo(_menuSupport);

  /// The eligible libraries the last [_applyQuery] ran against.
  Set<String> _appliedLibraryKeys = const {};

  /// What the Plex libraries behind this page listed, and for which set. Null
  /// until they answered, and when there are none to ask.
  LibraryMenuSupport? _menuSupport;
  String? _menuSupportFor;

  /// The sort in force: see [UnifiedCatalogPreferences.effectiveSort].
  UnifiedCatalogSort get _activeSort => _preferences.effectiveSort(_capabilities);

  /// The capability-derived view of the stored selection: what is actually
  /// applied, what the panel shows as active, and what the badge counts.
  UnifiedCatalogFilterSelection get _effectiveFilters => _preferences.filters.constrainedTo(_capabilities);

  /// Pushes the current preferences into the merge.
  ///
  /// Capabilities are computed from a *hypothetical* participating set rather
  /// than the live one, because the source restriction and the item filters are
  /// applied in the same call: asking the provider what participates today
  /// would evaluate the new genre filter against yesterday's backends.
  Future<void> _applyQuery({bool startIfNeeded = false}) {
    _focusAfterDelete = null;
    _appliedLibraryKeys = _knownLibraryKeys;
    final selection = _preferences.filters;
    final participating = widget.catalog.eligibleLibraries.where(selection.selects);
    final capabilities = _capabilitiesFor(participating);
    unawaited(_refreshMenuSupport(participating.toList()));
    final query = _wantedQuery(capabilities);
    // `startIfNeeded` means "start it if it is not running", not "start it
    // again". On the fase-7 shell this screen is rebuilt from nothing every
    // time the viewer leaves the destination and comes back, and restarting a
    // merge that is already loaded would throw away every page it holds and
    // re-ask every server for them — the reload hoofdstuk 24 forbids and
    // [DEC-069] promises this nested route does not cost.
    final alreadyRunning = !startIfNeeded || widget.catalog.hasStarted;
    if (alreadyRunning && query == widget.catalog.query && !_restrictionChanged(selection)) {
      return Future<void>.value();
    }
    return widget.catalog.setQuery(query, librarySelector: selection.restrictsSources ? selection.selects : null);
  }

  UnifiedFilterCapabilities _capabilitiesFor(Iterable<CatalogLibrary> participating) => unifiedFilterCapabilitiesFor(
    participating.map((l) => l.backend),
    kind: widget.catalog.query.kind,
  ).narrowedTo(_menuSupport);

  UnifiedCatalogQuery _wantedQuery(UnifiedFilterCapabilities capabilities) =>
      buildUnifiedCatalogQuery(kind: widget.catalog.query.kind, preferences: _preferences, capabilities: capabilities);

  /// Whether the running merge already answers the current preferences, so
  /// [_applyQuery] keeps it instead of starting a new one.
  bool get _runsWantedQuery {
    final selection = _preferences.filters;
    final participating = widget.catalog.eligibleLibraries.where(selection.selects);
    return widget.catalog.hasStarted &&
        _wantedQuery(_capabilitiesFor(participating)) == widget.catalog.query &&
        !_restrictionChanged(selection);
  }

  /// Asks the Plex libraries what they list, once per set of libraries, and
  /// applies the answer: a stored Dubbel only runs once the server has named it,
  /// and a sort it does not name has to fall back to title.
  Future<void> _refreshMenuSupport(List<CatalogLibrary> libraries) async {
    final key = ([for (final l in libraries) buildGlobalKey(l.serverId, l.libraryId)]..sort()).join('|');
    if (key == _menuSupportFor) return;
    _menuSupportFor = key;
    final manager = context.read<MultiServerProvider>().serverManager;
    final support = await loadLibraryMenuSupport(
      libraries: libraries,
      kind: widget.catalog.query.kind,
      clientFor: manager.getClient,
    );
    if (!mounted || key != _menuSupportFor) return;
    setState(() => _menuSupport = support);
    await _applyQuery();
  }

  /// Whether the participating library set would change, which a query
  /// comparison alone cannot see: server and library filters live outside
  /// [UnifiedCatalogQuery] by design (they are executed by leaving cursors out).
  bool _restrictionChanged(UnifiedCatalogFilterSelection selection) {
    final wouldParticipate = {
      for (final library in widget.catalog.eligibleLibraries.where(selection.selects))
        buildGlobalKey(library.serverId, library.libraryId),
    };
    final participating = {
      for (final library in widget.catalog.participatingLibraries) buildGlobalKey(library.serverId, library.libraryId),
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
      unawaited(UnifiedCatalogQueryStore.write(widget.catalog.query.kind, next));
    }
    // Hoofdstuk 7.6: "filter- of sorteermutatie → grid naar boven, focus blijft
    // op de actie totdat nieuwe data gereed is." Focus is already on the action
    // the panel restored it to; the scroll reset is this line.
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    await _applyQuery();
  }

  // ---------------------------------------------------------------------------
  // Activation — fase 4, and nothing else
  // ---------------------------------------------------------------------------

  Future<void> _activate(
    UnifiedMediaGroup group, {
    UnifiedActivationIntent intent = UnifiedActivationIntent.details,
    bool playDirectly = false,
    bool restartFromBeginning = false,
  }) async {
    await activateUnifiedMediaGroup(
      context,
      group: group,
      intent: intent,
      playDirectly: playDirectly,
      restartFromBeginning: restartFromBeginning,
      restoreTarget: TvFocusRestoreTarget(itemId: group.groupId),
      environment: _buildEnvironment(group),
      // I19: player return re-reads the concrete item that played and folds
      // it back into its group in place — no re-page, no lost scroll
      // position, no card that jumps under the cursor. `refreshItem` is a
      // no-op when the merge never popped this item (the shape every existing
      // callback already tolerates).
      onPlaybackReturned: (item) => unawaited(
        widget.catalog.refreshItem(item.globalKey, () async {
          final serverId = item.serverId;
          if (serverId == null) return null;
          return context.read<MultiServerProvider>().getClientForServer(ServerId(serverId))?.fetchItem(item.id);
        }),
      ),
    );
  }

  /// Hoofdstuk 23's "Bron wijzigen" menu action, on the same environment
  /// [_activate] builds.
  Future<void> _changeSourceFromCatalogMenu(UnifiedMediaGroup group) async {
    await chooseSourceForUnifiedMediaGroup(
      context,
      group: group,
      isOffline: context.read<OfflineModeProvider?>()?.isOffline ?? false,
      environment: _buildEnvironment(group),
      onPlaybackReturned: (item) => unawaited(
        widget.catalog.refreshItem(item.globalKey, () async {
          final serverId = item.serverId;
          if (serverId == null) return null;
          return context.read<MultiServerProvider>().getClientForServer(ServerId(serverId))?.fetchItem(item.id);
        }),
      ),
    );
  }

  UnifiedActivationEnvironment _buildEnvironment(UnifiedMediaGroup group) {
    final multiServer = context.read<MultiServerProvider>();
    final manager = multiServer.serverManager;
    final health = unifiedServerHealth(
      isOnline: manager.isServerOnline,
      authErrorServerIds: manager.authErrorServerIds,
    );
    return buildUnifiedActivationEnvironment(
      group: group,
      health: health,
      catalogServerIds: {for (final library in widget.catalog.participatingLibraries) library.serverId.value},
      // The provider notifies on every server health change, which is what
      // hoofdstuk 14.4 needs to disable a row under the cursor.
      availabilityRevision: multiServer,
      resolver: _sourceResolver(multiServer),
      onManageServers: widget.onManageServers,
    );
  }

  /// Hoofdstuk 23's menu, on the same live health read [_activate] uses.
  ///
  /// `isInContinueWatching` stays false: the complete catalogus is a library
  /// wall, and "Verwijder uit Verder kijken" on a card that is not in Verder
  /// kijken is an action with nothing to act on.
  Future<void> _openContextMenu(UnifiedMediaGroup group) async {
    final manager = context.read<MultiServerProvider>().serverManager;
    final health = unifiedServerHealth(
      isOnline: manager.isServerOnline,
      authErrorServerIds: manager.authErrorServerIds,
    );
    await showTvUnifiedContextMenu(
      context,
      group: group,
      availabilityFor: (source) => unifiedSourceAvailability(source, health),
      isOffline: context.read<OfflineModeProvider?>()?.isOffline ?? false,
      extraAction:
          unifiedManagementChoices(
            context,
            group,
            isOffline: context.read<OfflineModeProvider?>()?.isOffline ?? false,
          ).isEmpty
          ? null
          : (
              // "Beheren": the sheet behind it also holds the delete.
              label: t.mediaMenu.manage,
              onSelected: () => showUnifiedManagementMenu(
                context,
                group,
                isOffline: context.read<OfflineModeProvider?>()?.isOffline ?? false,
                onChanged: () => unawaited(widget.catalog.refreshInPlace()),
                onDeleted: (source) => _onSourceDeleted(group, source),
              ),
            ),
      onNavigate: (action) => switch (action) {
        UnifiedNavigationAction.playOrResume => _activate(
          group,
          intent: UnifiedActivationIntent.play,
          playDirectly: true,
        ),
        UnifiedNavigationAction.playFromBeginning => _activate(
          group,
          intent: UnifiedActivationIntent.play,
          playDirectly: true,
          restartFromBeginning: true,
        ),
        UnifiedNavigationAction.moreInfo => _activate(group),
        UnifiedNavigationAction.changeSource => _changeSourceFromCatalogMenu(group),
      },
    );
  }

  /// A card the remote stood on lost a copy to "Verwijderen van server". The
  /// card leaves in place when that was its only copy, and the remote moves to
  /// the card that takes its place (the next one, or the one before at the
  /// end). [_focusAfterDelete] asks again on the next catalog changes, because
  /// a restart of the catalog (the offline index's fail-closed reload) can
  /// rebuild the grid first; like [_jumpToLetter] it gives up as soon as the
  /// viewer moved on, and after [_restoreAttempts] tries.
  void _onSourceDeleted(UnifiedMediaGroup group, UnifiedMediaSource source) {
    final groups = widget.catalog.snapshot.groups;
    final index = groups.indexWhere((g) => g.groupId == group.groupId);
    final target = group.sources.length > 1
        ? group.groupId
        : index >= 0 && index + 1 < groups.length
        ? groups[index + 1].groupId
        : index > 0
        ? groups[index - 1].groupId
        : null;
    _focusedGroupId = target;
    _focusAfterDelete = target;
    _focusAfterDeleteAttempts = 0;
    if (!widget.catalog.removeDeletedSource(source.sourceKey)) unawaited(widget.catalog.refreshInPlace());
  }

  String? _focusAfterDelete;
  int _focusAfterDeleteAttempts = 0;

  void _landFocusAfterDelete() {
    final target = _focusAfterDelete;
    if (!mounted || target == null) return;
    // Late content may not take the remote back: another card, the header, the
    // filters or the top bar chosen in the meantime wins.
    if (_focusedGroupId != target || _remoteIsElsewhere() || ++_focusAfterDeleteAttempts > _restoreAttempts) {
      _focusAfterDelete = null;
      return;
    }
    if (_gridKey.currentState?.focusItem(target) ?? false) _focusAfterDelete = null;
  }

  /// The remote is on something outside the grid. A scope holding the focus
  /// is nobody's choice (that is where focus falls when the grid is rebuilt).
  bool _remoteIsElsewhere() {
    final primary = FocusManager.instance.primaryFocus;
    if (primary == null || primary is FocusScopeNode) return false;
    final gridContext = _gridKey.currentContext;
    final focusContext = primary.context;
    if (gridContext == null || focusContext is! Element) return true;
    var inGrid = identical(focusContext, gridContext);
    focusContext.visitAncestorElements((element) {
      if (!identical(element, gridContext)) return true;
      inGrid = true;
      return false;
    });
    return !inGrid;
  }

  /// The hoofdstuk 12.8 fan-out, built once per profile.
  ///
  /// Cached on the profile id rather than rebuilt per activation so its
  /// positive/negative cache actually survives between titles — a resolver
  /// recreated on every Select would re-ask every server for a title it
  /// resolved a minute ago. Null before a profile is bound, which degrades the
  /// picker to the sources this page merged rather than crashing.
  SourceAllResolver? _sourceResolver(MultiServerProvider multiServer) {
    final profileId = context.read<ActiveProfileProvider>().activeId;
    if (profileId == null) return null;
    if (_resolver != null && _resolverProfileId == profileId) return _resolver;
    _resolverProfileId = profileId;
    final manager = multiServer.serverManager;
    final hiddenLibraries = context.read<HiddenLibrariesProvider>();
    return _resolver = SourceAllResolver(
      profileId: profileId,
      // A19: the denominator is the profile's topology, not the live client
      // map. `eligibleSourceServers` documents why an expected server without
      // a client has to stay in the list instead of quietly leaving coverage
      // complete.
      serversFor: () => eligibleSourceServers(
        expectedServerIds: multiServer.expectedServerIds,
        visibleServerIds: multiServer.serverIds,
        clientFor: manager.getClient,
        isOnline: manager.isServerOnline,
        authErrorServerIds: manager.authErrorServerIds,
      ),
      // Library visibility, read live: the resolver is cached per profile and
      // must see a hide that lands after it was built. Server visibility is
      // already closed by the `isServerVisible` guard above; this closes the
      // other half, so a hidden library on a visible server cannot come back
      // as a picker row.
      hiddenLibraryKeysFor: () => hiddenLibraries.hiddenLibraryKeys,
      cache: ApiCache.forBackend(MediaBackend.plex),
    );
  }

  // ---------------------------------------------------------------------------
  // Panels
  // ---------------------------------------------------------------------------

  Future<void> _openFilters({required TvCatalogFilterSection initialSection}) async {
    final result = await showTvCatalogFilterPanel(
      context,
      selection: _preferences.filters,
      capabilities: _capabilities,
      libraries: widget.catalog.eligibleLibraries,
      initialSection: initialSection,
      clientFor: (serverId) => context.read<MultiServerProvider>().serverManager.getClient(ServerId(serverId)),
    );
    if (result == null || !mounted) return;
    await _updatePreferences(_preferences.copyWith(filters: result));
  }

  Future<void> _openSort() async {
    final result = await showTvCatalogSortPanel(context, selected: _activeSort, capabilities: _capabilities);
    if (result == null || !mounted) return;
    await _updatePreferences(_preferences.copyWith(sort: result));
  }

  // ---------------------------------------------------------------------------
  // Focus traversal (hoofdstuk 7.4)
  // ---------------------------------------------------------------------------

  /// UP or LEFT out of the header, into the root navigation.
  ///
  /// Hoofdstuk 7.4 asks for UP; the shell resolves what is up there. On the
  /// fase-7 TV root that is the top navigation, on the desktop rail it is the
  /// rail — see [TvRootShell] on why one method serves both.
  void _focusSidebar() => MainScreenFocusScope.of(context, listen: false)?.focusSidebar();

  // ---------------------------------------------------------------------------
  // The rail (CAT5 / DEC-093)
  // ---------------------------------------------------------------------------

  /// What this page is called in the `tv.catalog.*` automation ids, alongside
  /// `watchlist`, `requests` and `search`. Films and Series are one screen and
  /// two surfaces: a scenario that walks one must not address the other.
  String get _surface => widget.catalog.query.kind == MediaKind.movie ? 'movies' : 'series';

  /// LEFT off column 0, and LEFT off the one action an empty state has.
  ///
  /// The focus request is deferred a frame on purpose: the rail's nodes are
  /// only attached once the panel has been built, and `requestFocus` on a node
  /// that is not in the tree yet does nothing at all, and silently, which is the
  /// shape of bug this correctieronde keeps finding.
  ///
  /// An *already* open rail is the CAT17 case, and it takes the other branch
  /// for two reasons. It has to move the focus rather than return, because a
  /// rail standing open with the ring on a card is a page the remote cannot
  /// leave: this is the only LEFT the card offers. And it has to do it
  /// synchronously, because without a `setState` nothing schedules a frame, so
  /// a post-frame callback would simply never run, the same trap
  /// `TvCatalogFilterPanel._enterOptions` documents. The nodes are attached
  /// already, which is what makes that safe here and not on the opening path.
  void _openRail() {
    if (_railExpanded) {
      _focusRailEntry();
      return;
    }
    setState(() {
      _sidePanelKey = GlobalKey<TvCatalogSidePanelState>();
      _railExpanded = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_railExpanded) return;
      _focusRailEntry();
    });
  }

  /// Always Bronnen, per DEC-093, not the row last used. The rail is a short
  /// list the eye reads top to bottom, and opening it halfway down costs more
  /// than the press it saves.
  void _focusRailEntry() {
    if (widget.fullBleed) {
      _sidePanelKey.currentState?.focusEntry();
    } else if (_sourcesFocus.canRequestFocus) {
      _sourcesFocus.requestFocus();
    }
  }

  /// RIGHT or Menu out of the rail: back to the card it was opened from.
  ///
  /// [_focusGrid] prefers the remembered `groupId`, and the grid keys its nodes
  /// on that rather than on position, so the card survives the re-column from
  /// five back to six.
  void _closeRail() {
    if (!_railExpanded) return;
    setState(() => _railExpanded = false);
    final grid = _gridKey.currentState;
    if (grid != null && grid.hasFocusableCard) {
      grid.focusGrid();
      return;
    }
    // No grid to go back to: an error or a filtered-empty catalog. Its one
    // action autofocused when it was mounted, but that was before the rail took
    // the focus off it, and a page focused with nothing focused on it is one
    // the remote can neither move within nor leave.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _railExpanded) return;
      if (_stateActionFocus.canRequestFocus) _stateActionFocus.requestFocus();
    });
  }

  /// LEFT and DOWN off an edge of the rail: nothing at all.
  ///
  /// LEFT used to fall through to [_leaveRailUpwards] too (CAT19, Michel, 13
  /// September). The rail is already the leftmost content on the page, so a
  /// second LEFT there landed on the topnav's Films pill, and a third one
  /// walked sideways along the bar to Series — a filter session ending on a
  /// different catalog with no visual cue that a run of LEFT presses was about
  /// to leave the page. UP still reaches the topnav; only that direction says
  /// "leave the page".
  ///
  /// Explicit rather than left null. `FocusableWrapper` treats a missing
  /// handler as "not mine" and falls through to Flutter's own directional
  /// traversal, which from the last rail row walks sideways into the grid, and
  /// leaves the rail standing open with the focus somewhere else, which is the
  /// one state [_leaveRailUpwards] exists to prevent for UP.
  void _railEdge() {}

  /// UP off the first row of a full-bleed page: nothing is above it.
  void _noExit() {}

  void _leaveRailUpwards() {
    if (_railExpanded) setState(() => _railExpanded = false);
    _focusSidebar();
  }

  /// DOWN out of the top navigation.
  ///
  /// Hoofdstuk 7.4 said "focust de eerste headeractie"; since CAT5 there is no
  /// header action, so this lands on the content: the rail if it is open,
  /// otherwise the card the viewer was last on.
  @override
  void focusActiveTabIfReady() {
    if (!mounted) return;
    _wantsEntryFocus = true;
    _tryEntryFocus();
  }

  /// HERO7: this screen stays mounted underneath a pushed detail route (a
  /// nested route inside its own nested route), so on pop the grid still has
  /// the card's `FocusNode` — no rebuild needed, unlike [restoreFrom] which
  /// only ever applies at construction time. `containerId` is ignored: this
  /// grid is a single flat run of groups (see [TvDestinationFocusMemory]).
  @override
  bool restoreTvFocus(TvFocusRestoreTarget target) {
    final restored = _gridKey.currentState?.focusItem(target.itemId) ?? false;
    if (restored) _focusedGroupId = target.itemId;
    return restored;
  }

  /// Puts the remote on the content, once there is content to put it on.
  ///
  /// The header used to make this trivial: it exists from the first frame, so
  /// `focusActiveTabIfReady` could always land somewhere. A grid cannot promise
  /// that, because the stored preferences are read asynchronously and the skeleton
  /// stands in until the first page arrives, so the request is remembered and
  /// retried from the two places that produce a new frame with a grid in it:
  /// [_onCatalogChanged] and the end of [_restorePreferences].
  ///
  /// It gives up once the page has settled on a state that has no grid at all.
  /// Those states focus their own action ([TvCatalogEmptyState] autofocuses
  /// it), and a request left standing would steal the focus back off it the
  /// moment a late page arrived.
  void _tryEntryFocus() {
    if (!mounted || !_wantsEntryFocus) return;
    if (_railExpanded) {
      if (widget.fullBleed || _sourcesFocus.canRequestFocus) {
        _wantsEntryFocus = false;
        _focusRailEntry();
      }
      return;
    }
    final grid = _gridKey.currentState;
    if (grid != null && grid.hasFocusableCard) {
      _wantsEntryFocus = false;
      if (_entryOnFirstCard) {
        _entryOnFirstCard = false;
        grid.focusFirstCard();
      } else {
        grid.focusGrid();
      }
      return;
    }
    if (!_preferencesLoaded || widget.catalog.isInitialLoading) return;
    _wantsEntryFocus = false;
    // A choice in the panel that left no grid. The state's own autofocus does
    // not fire here: the row that was chosen on still held the focus when the
    // state was mounted, so nothing would be left holding it.
    if (_entryOnFirstCard) {
      _entryOnFirstCard = false;
      if (_stateActionFocus.canRequestFocus) _stateActionFocus.requestFocus();
    }
  }

  // ---------------------------------------------------------------------------
  // Scroll-away heading (A-06b)
  // ---------------------------------------------------------------------------

  /// The grid is on screen, not the skeleton and not one of the three states.
  bool get _showsGrid => _preferencesLoaded && widget.catalog.snapshot.groups.isNotEmpty;

  /// Folded away only over a grid: an empty state has no rows to be past.
  bool get _scrolled => _pastFirstRow && _showsGrid;

  void _onFocusedRow(int row) {
    final past = row > 0;
    if (past == _pastFirstRow) return;
    setState(() => _pastFirstRow = past);
    _syncPageScrolled();
  }

  /// The heading is coming back, so the page is at its top again: the first
  /// row belongs whole under it, poster to year. Moving UP onto row 0 already
  /// gets there through the grid's own clamp; this covers the other way back,
  /// UP out of the rail into the bar, which left the grid where it was and the
  /// first row cut off under the heading. Same motion as the heading, so the
  /// two arrive together.
  void _revealFirstRow() {
    if (!mounted || !_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels <= position.minScrollExtent) return;
    final duration = TvTopNavScrollAwayMotion.durationFor(context, showing: true);
    if (duration == Duration.zero) {
      position.jumpTo(position.minScrollExtent);
    } else {
      position.animateTo(position.minScrollExtent, duration: duration, curve: TvTopNavScrollAwayMotion.curve);
    }
  }

  /// Never called during a build: the shell listens to this flag.
  void _syncPageScrolled() {
    final pageScrolled = _pageScrolled;
    if (!mounted || pageScrolled == null) return;
    pageScrolled.value = _scrolled;
  }

  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final tk = tokens(context);
    // The shell owns its full-height lift; standalone catalogs retain their original lift without artwork.
    return DecoratedBox(
      decoration: TvShellSurface.isPresent(context)
          ? const BoxDecoration()
          : BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color.alphaBlend(tk.text.withValues(alpha: TvCatalogLayout.pageLift), tk.bg),
                  tk.bg,
                ],
                stops: const [0, 0.55],
              ),
            ),
      child: _buildPage(),
    );
  }

  /// Keep the density preference without fitting the posters into two rows.
  double get _densityScale => tvCatalogDensityScale(
    SettingsService.instanceOrNull?.read(SettingsService.libraryDensity) ?? LibraryDensity.defaultValue,
  );

  double _catalogCardWidth() {
    final size = MediaQuery.sizeOf(context);
    return TvCatalogGrid.forWidth(size.width, scale: TvLayoutConstants.scaleOf(context)).cardWidth * _densityScale;
  }

  Widget _buildPage() {
    if (widget.fullBleed) return _buildContentArea();
    final pageScrolled = _pageScrolled;
    // Folded away while the remote is past the first row, and back as soon as
    // it enters the top navigation: the shell shows the bar then, and the
    // heading belongs under it.
    final expanded = pageScrolled == null || !_scrolled || MainScreenFocusScope.isSidebarFocusedOf(context);
    final header = AutomationNode(
      id: AutomationIds.tvCatalogHeader,
      instance: _surface,
      role: 'region',
      state: () => {'collapsed': !expanded},
      // The tags are capped here and uncapped in the rail: the heading has
      // one line and no way to scroll, the panel wraps.
      child: TvCatalogHeaderBar(
        title: widget.title,
        tags: _railExpanded ? const [] : _selectionTags(),
        maxCardWidth: _catalogCardWidth(),
      ),
    );
    if (pageScrolled == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          Expanded(child: _buildContentArea()),
        ],
      );
    }
    // The flag the shell reads follows what this build decided, a frame later
    // at most (a filter that empties the grid, a late first page).
    if (pageScrolled.value != _scrolled) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _syncPageScrolled());
    }
    if (expanded && !_wasExpanded) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _revealFirstRow());
    }
    _wasExpanded = expanded;
    final size = MediaQuery.sizeOf(context);
    final frame = TvScrollAwayPage.foldedGridFrame(size: size);
    return TvScrollAwayPage(
      expanded: expanded,
      topBand: TvShellSurface.topBandHeightOf(context),
      // Keep the active row clear of overscan; the next row is a scroll hint.
      foldedTop: frame.top,
      foldedOverhang: frame.overhang,
      fitBody: !_showsGrid,
      header: header,
      body: _buildContentArea(),
    );
  }

  /// The grid, with the rail standing beside it — the shared placement of
  /// [TvCatalogRailScaffold], which this screen used to own outright. On a
  /// full-bleed page the controls are a panel over the grid instead.
  Widget _buildContentArea() {
    final scale = TvLayoutConstants.scaleOf(context);
    return TvCatalogRailScaffold(
      overlay: widget.fullBleed,
      cardHeight: (cardWidth) => TvCatalogLayout.cardHeight(cardWidth, scale),
      rail: _railExpanded
          ? AutomationNode(
              id: AutomationIds.tvCatalogRail,
              instance: _surface,
              role: 'region',
              child: widget.fullBleed
                  ? _buildSidePanel(scale)
                  : TvCatalogFilterRailPanel(
                      key: tvCatalogFilterRailKey,
                      scale: scale,
                      rows: _railRows(),
                      tags: _selectionTags(capped: false),
                      onClear: _visit.canClear(_preferences.filters) ? _clearFilters : null,
                      clearFocusNode: _clearFocus,
                      onClearNavigateUp: () => _sortFocus.requestFocus(),
                      onClearNavigateDown: _railEdge,
                      onClearNavigateLeft: _railEdge,
                      onClearNavigateRight: _closeRail,
                      onClearBack: _closeRail,
                    ),
            )
          : null,
      body: _buildBody(),
    );
  }

  Widget _buildSidePanel(double scale) {
    final filters = _effectiveFilters;
    final itemFilters = filters.itemFilterCount;
    return TvCatalogSidePanel(
      key: _sidePanelKey,
      scale: scale,
      surface: _surface,
      selection: _preferences.filters,
      capabilities: _capabilities,
      libraries: widget.catalog.eligibleLibraries,
      clientFor: (serverId) => context.read<MultiServerProvider>().serverManager.getClient(ServerId(serverId)),
      sort: _activeSort,
      sourcesValue: _sourcesLabel(filters) ?? t.unifiedCatalog.allSources,
      filtersValue: itemFilters == 0
          ? t.unifiedCatalog.rail.noFilters
          : t.unifiedCatalog.rail.filtersActive(count: itemFilters),
      tags: _selectionTags(capped: false),
      onChooseSort: (sort) => _chooseFromPanel(_preferences.copyWith(sort: sort)),
      onApplyFilters: (filters) => _chooseFromPanel(_preferences.copyWith(filters: filters)),
      onClose: _closeRail,
      onJump: _activeSort.field == UnifiedCatalogSortField.title ? _jumpToLetter : null,
    );
  }

  /// Spring naar. The panel closes and the ring stays on its card until the
  /// letter is found, which on a big catalog can mean loading further: moving
  /// on in the meantime wins, because late content may not take the remote back.
  Future<void> _jumpToLetter(String letter) async {
    _closeRail();
    final startedOn = _focusedGroupId;
    final target = await tvCatalogJumpTarget(
      widget.catalog,
      letter,
      descending: _activeSort.direction == LibrarySortDirection.descending,
    );
    if (!mounted || target == null) return;
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || _focusedGroupId != startedOn) return;
    if (_gridKey.currentState?.focusItem(target) ?? false) _focusedGroupId = target;
  }

  /// A choice in the side panel: the panel closes and the ring goes to the
  /// first card. Asked for through the entry focus, because a change of sort or
  /// filter replaces the grid and the first card only exists once the new page
  /// has landed. An unchanged choice leaves the same grid standing, so that one
  /// is sent to its top here.
  Future<void> _chooseFromPanel(UnifiedCatalogPreferences next) async {
    setState(() => _railExpanded = false);
    _focusedGroupId = null;
    _focusAfterDelete = null;
    _entryOnFirstCard = true;
    _wantsEntryFocus = true;
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    await _updatePreferences(next);
    if (mounted) WidgetsBinding.instance.addPostFrameCallback((_) => _tryEntryFocus());
  }

  double _railLeading(double width) =>
      widget.fullBleed ? 0 : TvCatalogRailScaffold.leadingFor(width, expanded: _railExpanded);

  List<TvCatalogSelectionTag> _selectionTags({bool capped = true}) => tvCatalogSelectionTags(
    filters: _effectiveFilters,
    sort: _activeSort,
    sourcesLabel: _sourcesLabel(_effectiveFilters),
    capabilities: _capabilities,
    overflowAfter: capped ? TvCatalogLayout.tagOverflowThreshold : null,
    omitDefaultSort: widget.fullBleed,
  );

  /// Clears what the viewer filtered, from the rail's Wissen row or from the
  /// filtered-empty state's own button. On a visit that is back to the filter
  /// it opened on ([CatalogVisit]), not to everything.
  ///
  /// The focus move is not optional. Wissen is only drawn while something is
  /// filtered, so pressing it removes the row the remote is standing on.
  /// Without this line the ring does not vanish, which is what makes the bug
  /// easy to miss: Flutter hands it to whatever sibling survives, and measured
  /// here that is Sortering, one row further from where the viewer was. Naming
  /// the destination is the difference between a move the viewer can follow and
  /// one the framework picked. From the empty state the guard is false and
  /// nothing moves, because there the button survives its own press.
  Future<void> _clearFilters() {
    if (_clearFocus.hasFocus) _filtersFocus.requestFocus();
    return _updatePreferences(_preferences.copyWith(filters: UnifiedCatalogFilterSelection.empty));
  }

  List<TvCatalogFilterRailRow> _railRows() {
    final filters = _effectiveFilters;
    final itemFilters = filters.itemFilterCount;
    return [
      TvCatalogFilterRailRow(
        icon: Symbols.dns_rounded,
        label: t.unifiedCatalog.rail.sources,
        automationInstance: '$_surface.sources',
        value: _sourcesLabel(filters) ?? t.unifiedCatalog.allSources,
        focusNode: _sourcesFocus,
        onPressed: () => _openFilters(initialSection: TvCatalogFilterSection.servers),
        onNavigateUp: _leaveRailUpwards,
        onNavigateDown: () => _filtersFocus.requestFocus(),
        onNavigateLeft: _railEdge,
        onNavigateRight: _closeRail,
        onBack: _closeRail,
      ),
      TvCatalogFilterRailRow(
        icon: Symbols.filter_list_rounded,
        label: t.unifiedCatalog.filters.title,
        automationInstance: '$_surface.filters',
        value: itemFilters == 0
            ? t.unifiedCatalog.rail.noFilters
            : t.unifiedCatalog.rail.filtersActive(count: itemFilters),
        focusNode: _filtersFocus,
        onPressed: () => _openFilters(initialSection: TvCatalogFilterSection.status),
        onNavigateUp: () => _sourcesFocus.requestFocus(),
        onNavigateDown: () => _sortFocus.requestFocus(),
        onNavigateLeft: _railEdge,
        onNavigateRight: _closeRail,
        onBack: _closeRail,
      ),
      TvCatalogFilterRailRow(
        icon: Symbols.swap_vert_rounded,
        label: t.unifiedCatalog.sort.title,
        automationInstance: '$_surface.sort',
        value: sortLabel(_activeSort),
        focusNode: _sortFocus,
        onPressed: _openSort,
        onNavigateUp: () => _filtersFocus.requestFocus(),
        onNavigateDown: _visit.canClear(_preferences.filters) ? () => _clearFocus.requestFocus() : _railEdge,
        onNavigateLeft: _railEdge,
        onNavigateRight: _closeRail,
        onBack: _closeRail,
      ),
    ];
  }

  /// "All sources" until something is excluded, then how many are left.
  String? _sourcesLabel(UnifiedCatalogFilterSelection filters) {
    if (!filters.restrictsSources) return null;
    final count = widget.catalog.participatingLibraries.map((l) => l.serverId.value).toSet().length;
    return formatSourceCount(count);
  }

  /// Names a non-content state (`empty`, `filtered_empty`, `error`) so a
  /// scenario can tell them apart without reading the words, the same way the
  /// kijklijst and Zoeken do.
  Widget _state(String which, Widget child) => AutomationNode(
    id: AutomationIds.tvCatalogState,
    instance: '$_surface.$which',
    role: 'region',
    focusNode: _stateActionFocus,
    child: child,
  );

  Widget _buildBody() {
    final catalog = widget.catalog;
    final snapshot = catalog.snapshot;

    if (!_preferencesLoaded || (catalog.isInitialLoading && snapshot.groups.isEmpty)) {
      return TvCatalogSkeletonGrid(
        key: tvCatalogSkeletonKey,
        reservedLeading: _railLeading(MediaQuery.sizeOf(context).width),
        fullBleed: widget.fullBleed,
        densityScale: _densityScale,
      );
    }

    // Hoofdstuk 29: a full-page error only when there is no usable catalog at
    // all. Anything that loaded stays on screen, however many libraries failed.
    if (snapshot.groups.isEmpty) {
      if (snapshot.initialLoadFailed || catalog.loadFailed) {
        return _state(
          'error',
          TvCatalogEmptyState(
            title: t.unifiedCatalog.states.errorTitle,
            body: t.unifiedCatalog.states.errorBody,
            actionLabel: t.common.retry,
            onActionFocusNode: _stateActionFocus,
            onAction: catalog.refresh,
            onActionNavigateLeft: _openRail,
          ),
        );
      }
      // An empty *filtered* result is a different situation from an empty
      // catalog, and needs a different way out (hoofdstuk 29).
      if (!_effectiveFilters.isEmpty && _visit.canClear(_preferences.filters)) {
        return _state(
          'filtered_empty',
          TvCatalogEmptyState(
            title: t.unifiedCatalog.states.filterEmptyTitle,
            body: t.unifiedCatalog.states.filterEmptyBody,
            actionLabel: t.unifiedCatalog.states.clearFilters,
            onActionFocusNode: _stateActionFocus,
            onAction: _clearFilters,
            onActionNavigateLeft: _openRail,
          ),
        );
      }
      // The third state carries an action for the same reason the other two do,
      // and not because there is much to retry: `TvCatalogEmptyState` draws
      // *only* the button, so a state without one has no focusable widget at
      // all. Alle films on a server with no films then stood as a page the
      // remote could neither move within nor leave, and closing the rail over
      // it landed the focus nowhere — the CAT12 hole, in the one state CAT12's
      // fix did not reach. Verversen is also the honest offer here: an empty
      // catalog is usually a scan that has not finished.
      return _state(
        'empty',
        TvCatalogEmptyState(
          title: t.unifiedCatalog.states.emptyTitle,
          body: t.unifiedCatalog.states.emptyBody,
          actionLabel: t.common.retry,
          onActionFocusNode: _stateActionFocus,
          onAction: catalog.refresh,
          onActionNavigateLeft: _openRail,
        ),
      );
    }

    return AutomationNode(
      id: AutomationIds.tvCatalogGrid,
      instance: _surface,
      role: 'grid',
      child: TvUnifiedMediaGrid(
        key: _gridKey,
        controller: _scrollController,
        initialFocusedGroupId: _focusedGroupId,
        onFocusedGroupChanged: (groupId) => _focusedGroupId = groupId,
        onFocusedRow: _pageScrolled == null ? null : _onFocusedRow,
        // Keep the active row whole while the next row peeks into view.
        rowAligned: widget.fullBleed || _pageScrolled != null,
        fitScale: _densityScale,
        fullBleed: widget.fullBleed,
        densityScale: _densityScale,
        activeSort: _activeSort,
        groups: snapshot.groups,
        hasMore: snapshot.hasMore,
        isLoadingMore: catalog.isLoadingMore,
        onLoadMore: catalog.loadMore,
        onActivate: _activate,
        onContextMenu: _openContextMenu,
        // Explicit, not null: a card without a handler falls through to
        // directional traversal, which would find the bar.
        onExitTop: widget.fullBleed ? _noExit : _focusSidebar,
        onEmptied: widget.fullBleed ? _openRail : null,
        onExitLeft: _openRail,
        // Menu on a card, but only while the rail is standing open: an open
        // surface answers Back before the shell's own chain does, the rule the
        // rail rows already follow with their `onBack: _closeRail`. Null with the
        // rail closed, so Menu on the catalog itself keeps going where it went
        // (CAT17).
        onBack: _railExpanded ? _closeRail : null,
        reservedLeading: _railLeading(MediaQuery.sizeOf(context).width),
        automationSurface: _surface,
        clientFor: (serverId) => context.read<MultiServerProvider>().serverManager.getClient(ServerId(serverId)),
        footer: TvUnifiedGridFooter(
          loadedCount: snapshot.groups.length,
          isComplete: snapshot.isComplete,
          isLoadingMore: catalog.isLoadingMore,
          failedLibraryCount: snapshot.failedLibraryIds.length,
        ),
      ),
    );
  }
}
