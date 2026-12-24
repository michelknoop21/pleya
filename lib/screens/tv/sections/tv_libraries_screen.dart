/// Mijn Pleya ▸ Bibliotheken on TV — bronbeheer, not a second browsing screen
/// (LIB7, [DEC-092](../../../../docs/DECISIONS.md#dec-092), mockup 27 A/B/C/D).
///
/// The shared [LibrariesScreen] keeps serving desktop and mobile unchanged —
/// DEC-092 is TV-only. This screen replaces it on TV: a library is a
/// management row (kind, item count, visible/hidden), not a tab bar with its
/// own Aanbevolen/Bladeren/Collecties/Playlists. Browsing a library's content
/// now goes through the existing unified catalog with that library as a
/// source filter (state D), the same "Alle N" mechanism ROW1c already opens
/// with a preset filter.
///
/// **What this round deliberately does not build.** "Mappen bladeren"
/// (mockup 27 B) needs its own TV folder-tree navigator; none exists today
/// (`FolderTreeView` is a mode inside the mobile/desktop Browse tab that this
/// decision removes). Building one is a distinct workitem, not a silent
/// addition to LIB7's scope. Per-library item counts have no cheap existing
/// source either — no client method returns one without paging the library —
/// so this screen fetches them lazily, one bounded page per row, after the
/// page has already painted.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../../automation/automation_ids.dart';
import '../../../assistant/assistant_controller.dart';
import '../../../assistant/assistant_tool_context.dart';
import '../../../focus/focus_memory_tracker.dart';
import '../../../focus/key_event_utils.dart';
import '../../../focus/dpad_navigator.dart';
import '../../../i18n/strings.g.dart';
import '../../../media/library_query.dart';
import '../../../media/media_kind.dart';
import '../../../media/media_library.dart';
import '../../../mixins/refreshable.dart';
import '../../../navigation/tv/tv_content_route_registry.dart';
import '../../../providers/hidden_libraries_provider.dart';
import '../../../providers/libraries_provider.dart';
import '../../../providers/multi_server_provider.dart';
import '../../../providers/unified_catalogs.dart';
import '../../../services/unified_catalog/source_cursor.dart';
import '../../../services/unified_catalog/unified_catalog_filters.dart';
import '../../../theme/mono_tokens.dart';
import '../../../utils/app_logger.dart';
import '../../../utils/dialogs.dart';
import '../../../utils/layout_constants.dart';
import '../../../utils/library_grouping.dart';
import '../../../utils/provider_extensions.dart';
import '../../../utils/snackbar_helper.dart';
import '../../../widgets/tv/tv_cinema_libraries.dart';
import '../../../utils/tv_hig.dart';
import '../../../widgets/tv/tv_page_surface.dart';
import '../../../widgets/tv/tv_panel_primitives.dart';
import '../assistant/tv_assistant_screen.dart';
import '../../libraries/library_maintenance.dart';
import '../tv_unified_catalog_screen.dart';
import 'tv_library_action_sheet.dart';

/// One admin action a library row's action sheet may offer (mockup 27 B).
enum TvLibraryAction { openInCatalog, refreshMetadata, scan, toggleVisibility, analyze, emptyTrash, askBigP }

/// Which actions [library] offers, in the order mockup 27 B draws them.
///
/// Library maintenance (metadata refresh, scan, analyze, empty trash) is
/// [maintenance]: what the library's own client offers this profile (see
/// `libraryMaintenanceFor`), the same list the shared [LibrariesScreen] menu
/// uses. Without it only the profile actions remain. Openen in catalogus only
/// makes sense for a library the unified catalog actually browses: a film or
/// series library that [isCatalogLibraryVisible] lets in. A library hidden on
/// its server (Plex) or for this profile ([isHidden]) is no catalog source, so
/// opening it there would drop the source filter and show every source (A-04).
List<TvLibraryAction> tvLibraryActionsFor(
  MediaLibrary library, {
  List<LibraryMaintenance> maintenance = const [],
  bool canAskBigP = false,
  bool isHidden = false,
}) {
  final isFilmOrSeries = library.kind == MediaKind.movie || library.kind == MediaKind.show;
  final isCatalogable = isFilmOrSeries && isCatalogLibraryVisible(library, hiddenForProfile: isHidden);
  return [
    if (isCatalogable) TvLibraryAction.openInCatalog,
    if (maintenance.contains(LibraryMaintenance.refreshMetadata)) TvLibraryAction.refreshMetadata,
    if (maintenance.contains(LibraryMaintenance.scan)) TvLibraryAction.scan,
    TvLibraryAction.toggleVisibility,
    if (maintenance.contains(LibraryMaintenance.analyze)) TvLibraryAction.analyze,
    if (maintenance.contains(LibraryMaintenance.emptyTrash)) TvLibraryAction.emptyTrash,
    // DEC-142: Big P with this library as context, only where the
    // AssistantController shows him at all.
    if (canAskBigP && library.serverId != null) TvLibraryAction.askBigP,
  ];
}

class TvLibrariesScreen extends StatefulWidget {
  const TvLibrariesScreen({super.key});

  @override
  State<TvLibrariesScreen> createState() => TvLibrariesScreenState();
}

class TvLibrariesScreenState extends State<TvLibrariesScreen> implements FocusableTab, LibraryLoadable, Refreshable {
  final FocusMemoryTracker _nodes = FocusMemoryTracker(debugLabelPrefix: 'tvLibraries');
  final FocusNode _refreshAllNode = FocusNode(debugLabel: 'tvLibraries.refreshAll');
  final FocusNode _reorderNode = FocusNode(debugLabel: 'tvLibraries.reorder');

  /// `globalKey -> totalCount`. Absent while the row's own request is still in
  /// flight; a failed request leaves the row without a count rather than
  /// retrying in a loop.
  final Map<String, int> _counts = {};

  bool _reordering = false;
  bool _consumeReorderBackRelease = false;

  void _setReordering(bool value) {
    setState(() => _reordering = value);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (value) {
        _reorderNode.requestFocus();
      } else {
        final focused = _nodes.nodeFor(_nodes.lastFocusedKey ?? '');
        if (focused?.hasFocus == true && focused?.context != null) {
          Scrollable.ensureVisible(focused!.context!, alignment: .5);
        }
      }
    });
  }

  KeyEventResult _handleReorderBack(FocusNode node, KeyEvent event) {
    // The Apple TV helper dismisses on down. Consume its matching release
    // after rebuilding the normal list so the shell cannot also pop it.
    if (event.logicalKey.isBackKey && event is KeyUpEvent && _consumeReorderBackRelease) {
      _consumeReorderBackRelease = false;
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent) _consumeReorderBackRelease = false;
    if (!_reordering) return KeyEventResult.ignored;
    return handleBackKeyAction(event, () {
      _consumeReorderBackRelease = event is KeyDownEvent;
      _setReordering(false);
    });
  }

  String? _selectedLibraryKey;
  Set<String> _knownKeys = {};

  void _selectLibrary(String key) {
    if (_selectedLibraryKey != key) setState(() => _selectedLibraryKey = key);
  }

  /// Set by [loadLibraryByKey], consumed by the very next
  /// [focusActiveTabIfReady]. `main_screen.dart`'s `_selectLibrary` calls both
  /// back-to-back in the same postFrameCallback; `FocusMemoryTracker.lastFocusedKey`
  /// only updates once the focus manager applies the pending change (a
  /// microtask later), so reading it here would still see the *previous*
  /// row and this method would win the race and refocus that instead.
  String? _pendingExplicitFocusKey;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadCounts());
  }

  @override
  void dispose() {
    _nodes.dispose();
    _refreshAllNode.dispose();
    _reorderNode.dispose();
    super.dispose();
  }

  Future<void> _loadCounts() async {
    if (!mounted) return;
    final libraries = context.read<LibrariesProvider>().libraries;
    for (final library in libraries) {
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
      // No count for this row. Not retried: a library that cannot answer a
      // one-item page will not answer a retry either, and this screen has no
      // reason to hammer a server that is already struggling.
      appLogger.d('TvLibrariesScreen: count fetch failed for ${library.globalKey}: $e');
    }
  }

  @override
  void refresh() {
    _counts.clear();
    context.read<LibrariesProvider>().refresh();
    _loadCounts();
  }

  /// Where the remote lands on first entry: the last row it stood on, or —
  /// mockup 27 A draws the ring on the first row, not on a header action —
  /// the first library. Only when there is truly nothing to focus (the
  /// empty-libraries state) does this fall through to the header, which is
  /// also the one place a viewer can still act from there (Alles vernieuwen).
  @override
  void focusActiveTabIfReady() {
    final pending = _pendingExplicitFocusKey;
    _pendingExplicitFocusKey = null;
    final currentKeys = _currentLibraries().map((l) => l.globalKey).toSet();
    // A key naming a library that no longer exists (server offline, list
    // changed since this was last the focused row) is exactly the stale-node
    // trap CAT16/LAND5 already found elsewhere: `canRequestFocus` is true on
    // a detached node too, so `requestFocus()` silently no-ops and this
    // method must not `return` believing it worked.
    final key =
        [pending, _nodes.lastFocusedKey].firstWhere((k) => k != null && currentKeys.contains(k), orElse: () => null) ??
        _firstRowKey(groupLibrariesByFirstAppearance(_currentLibraries()));
    if (key != null) {
      final node = _nodes.get(key);
      if (node.canRequestFocus) {
        node.requestFocus();
        return;
      }
    }
    if (_refreshAllNode.canRequestFocus) _refreshAllNode.requestFocus();
  }

  List<MediaLibrary> _currentLibraries() => context.read<LibrariesProvider>().libraries;

  /// Hoofdstuk 6.4's compatibility adapter (see `main_screen.dart`'s
  /// `_selectLibrary`): puts the remote on the row for [libraryGlobalKey].
  ///
  /// A library row no longer opens content directly — DEC-092 replaced that
  /// with the action sheet's "Openen in catalogus" — so the honest equivalent
  /// of "load this library" here is "show me that row", not a route push.
  ///
  /// Synchronous, like `TvMyPleyaScreenState.focusKey` — no postFrameCallback
  /// of its own. The caller (`main_screen.dart`'s `_selectLibrary`) already
  /// wraps this whole call in one to let the section's own route mount first;
  /// a second, nested postFrameCallback here would defer the actual
  /// `requestFocus()` to a frame after the one the caller already waited for.
  @override
  void loadLibraryByKey(String libraryGlobalKey) {
    _pendingExplicitFocusKey = libraryGlobalKey;
    final node = _nodes.get(libraryGlobalKey);
    if (node.canRequestFocus) node.requestFocus();
  }

  void _openActionSheet(MediaLibrary library, {required bool isHidden}) {
    unawaited(
      showTvLibraryActionSheet(
        context,
        library: library,
        isHidden: isHidden,
        // No provider (a bare test harness) means no proof of rights.
        maintenance: switch (context.read<MultiServerProvider?>()) {
          final multiServer? => libraryMaintenanceFor(libraryMaintenanceClient(multiServer.serverManager, library)),
          null => const [],
        },
        onOpenInCatalog: () => _openInCatalog(library),
        onMaintenance: (action) => _maintain(library, action),
        onToggleVisibility: () => _toggleVisibility(library, isHidden: isHidden),
        canAskBigP:
            (context.read<AssistantController?>()?.availability ?? AssistantAvailability.hidden) !=
            AssistantAvailability.hidden,
        onAskBigP: () => _askBigP(library),
      ),
    );
  }

  /// "Vraag Big P" with this library as the screen context: the surface
  /// opens with the keyboard up, so "scan deze bibliotheek" means this one.
  void _askBigP(MediaLibrary library) {
    final screenContext = AssistantScreenContext(serverId: library.serverId, libraryId: library.id);
    final screenKey = GlobalKey(debugLabel: 'tvAssistant_context');
    Widget builder(BuildContext _) => TvAssistantScreen(key: screenKey, screenContext: screenContext);
    final nested = openTvContentRoute(id: 'tvAssistant_${library.globalKey}', builder: builder, screenKey: screenKey);
    if (nested == null) {
      Navigator.of(context).push(MaterialPageRoute<void>(builder: builder));
    }
  }

  void _openInCatalog(MediaLibrary library) {
    final catalogs = context.read<UnifiedCatalogs>();
    final kind = library.kind == MediaKind.show ? MediaKind.show : MediaKind.movie;
    Widget builder(BuildContext _) => TvUnifiedCatalogScreen(
      catalog: catalogs.forKind(kind),
      title: kind == MediaKind.show ? t.unifiedCatalog.discovery.allSeries : t.unifiedCatalog.discovery.allMovies,
      initialFilterOverride: UnifiedCatalogPreferences(
        filters: UnifiedCatalogFilterSelection(libraryKeys: {library.globalKey}),
      ),
    );
    // SYS-1d: on TV this keeps the shell/top navigation, the same registry
    // path `media_navigation_helper.dart`'s collection opener uses. Off TV,
    // or in a test that never mounted the shell, `openTvContentRoute` answers
    // null and this falls back to the plain push it always did.
    final nested = openTvContentRoute(id: 'tvLibraryCatalog_${library.globalKey}', builder: builder);
    if (nested == null) {
      Navigator.of(context).push(MaterialPageRoute<void>(builder: builder));
    }
  }

  Future<void> _confirmAndRun({
    required String title,
    required String message,
    required Future<void> Function() action,
    required String successMessage,
    required String failureMessage,
  }) async {
    final confirmed = await showConfirmDialog(context, title: title, message: message, confirmText: t.common.confirm);
    if (!confirmed || !mounted) return;
    try {
      await action();
      if (mounted) showSuccessSnackBar(context, successMessage);
    } catch (e) {
      appLogger.w('TvLibrariesScreen: action failed: $e');
      if (mounted) showErrorSnackBar(context, failureMessage);
    }
  }

  /// Runs [action] on the library's own client, never another server's. The
  /// client is resolved again after the confirmation, so a right revoked
  /// while the dialog was open starts nothing.
  Future<void> _maintain(MediaLibrary library, LibraryMaintenance action) {
    Future<void> run() {
      final client = libraryMaintenanceClient(context.read<MultiServerProvider>().serverManager, library);
      if (client == null) throw Exception(t.errors.noClientAvailable);
      return runLibraryMaintenance(client, action, library.id);
    }

    return switch (action) {
      LibraryMaintenance.scan => _scanConfirmation(library).then(
        (message) async => message == null || !mounted
            ? null
            : _confirmAndRun(
                title: t.libraries.scanLibrary,
                message: message,
                action: run,
                successMessage: t.messages.libraryScanStarted(title: library.title),
                failureMessage: t.libraries.failedToScan,
              ),
      ),
      LibraryMaintenance.analyze => _confirmAndRun(
        title: t.libraries.analyzeLibrary,
        message: t.libraries.analyzeLibraryConfirm(title: library.title),
        action: run,
        successMessage: t.libraries.analysisStarted(title: library.title),
        failureMessage: t.libraries.failedToAnalyze,
      ),
      LibraryMaintenance.refreshMetadata => _confirmAndRun(
        title: t.libraries.refreshMetadata,
        message: t.libraries.refreshMetadataConfirm(title: library.title),
        action: run,
        successMessage: t.messages.metadataRefreshStarted(title: library.title),
        failureMessage: t.libraries.failedToRefreshMetadata,
      ),
      LibraryMaintenance.emptyTrash => _confirmAndRun(
        title: t.libraries.emptyTrash,
        message: t.libraries.emptyTrashConfirm(title: library.title),
        action: run,
        successMessage: t.libraries.trashEmptied(title: library.title),
        failureMessage: t.libraries.failedToEmptyTrash,
      ),
    };
  }

  final _scanQuestion = ScanQuestion();

  /// The scan question, with the server's next planned scan when it has one;
  /// null while an earlier one is still being prepared.
  Future<String?> _scanConfirmation(MediaLibrary library) {
    final is24Hour = MediaQuery.alwaysUse24HourFormatOf(context);
    final client = libraryMaintenanceClient(context.read<MultiServerProvider>().serverManager, library);
    return _scanQuestion.ask(client, library, is24Hour: is24Hour);
  }

  Future<void> _toggleVisibility(MediaLibrary library, {required bool isHidden}) async {
    final hidden = context.read<HiddenLibrariesProvider>();
    if (isHidden) {
      await hidden.unhideLibrary(library.globalKey);
    } else {
      await hidden.hideLibrary(library.globalKey);
    }
  }

  @override
  Widget build(BuildContext context) {
    final librariesProvider = context.watch<LibrariesProvider>();
    final libraries = librariesProvider.libraries;
    final hiddenKeys = context.watch<HiddenLibrariesProvider>().hiddenLibraryKeys;
    final currentKeys = libraries.map((library) => library.globalKey).toSet();
    if (!setEquals(_knownKeys, currentKeys)) {
      final lostFocus = _nodes.hasFocus && !currentKeys.contains(_nodes.lastFocusedKey);
      _knownKeys = currentKeys;
      _counts.removeWhere((key, _) => !currentKeys.contains(key));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _nodes.pruneExcept(_currentLibraries().map((library) => library.globalKey).toSet());
        if (lostFocus) focusActiveTabIfReady();
      });
    }

    if (libraries.isEmpty) {
      return TvPageSurface(
        title: t.libraries.title,
        automationInstance: 'libraries',
        trailing: TvPanelButton(
          scale: TvLayoutConstants.scaleOf(context),
          label: t.libraries.refreshAllLibraries,
          icon: Symbols.refresh_rounded,
          primary: false,
          focusNode: _refreshAllNode,
          automationId: AutomationIds.myPleyaSectionTile,
          automationInstance: 'libraries.refresh',
          onPressed: refresh,
        ),
        children: [
          if (librariesProvider.isLoading)
            const Center(child: CircularProgressIndicator())
          else
            Text(
              librariesProvider.errorMessage ?? t.libraries.noLibrariesFound,
              style: TextStyle(color: tokens(context).textMuted),
            ),
        ],
      );
    }

    final groups = groupLibrariesByFirstAppearance(libraries);
    final ordered = [for (final key in groups.serverOrder) ...groups.byServer[key]!];
    final selected = ordered.firstWhere(
      (library) => library.globalKey == _selectedLibraryKey,
      orElse: () => ordered.first,
    );
    final scale = TvLayoutConstants.scaleOf(context);
    final hig = TvHig.of(context);

    return Focus(
      onKeyEvent: _handleReorderBack,
      child: TvCinemaLibraryBackdrop(
        child: TvPageSurface(
          title: t.libraries.title,
          eyebrow: t.navigation.myPleya,
          automationInstance: _reordering ? 'libraries.reorder' : 'libraries',
          trailing: _reordering
              ? TvPanelButton(
                  scale: scale,
                  label: t.unifiedCatalog.homeRows.done,
                  icon: Symbols.check_rounded,
                  primary: false,
                  focusNode: _reorderNode,
                  automationId: AutomationIds.myPleyaSectionTile,
                  automationInstance: 'libraries.done',
                  onNavigateDown: () => _nodes.get(ordered.first.globalKey).requestFocus(),
                  onPressed: () => _setReordering(false),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TvPanelButton(
                      scale: scale,
                      label: t.libraries.refreshAllLibraries,
                      icon: Symbols.refresh_rounded,
                      primary: false,
                      focusNode: _refreshAllNode,
                      automationId: AutomationIds.myPleyaSectionTile,
                      automationInstance: 'libraries.refresh',
                      onNavigateRight: libraries.length > 1 ? () => _reorderNode.requestFocus() : null,
                      onNavigateDown: () => _nodes.get(ordered.first.globalKey).requestFocus(),
                      onPressed: refresh,
                    ),
                    if (libraries.length > 1) ...[
                      SizedBox(width: 20 * hig),
                      TvPanelButton(
                        scale: scale,
                        label: t.libraries.reorder,
                        icon: Symbols.swap_vert_rounded,
                        primary: false,
                        focusNode: _reorderNode,
                        automationId: AutomationIds.myPleyaSectionTile,
                        automationInstance: 'libraries.reorder',
                        onNavigateLeft: () => _refreshAllNode.requestFocus(),
                        onNavigateDown: () => _nodes.get(ordered.first.globalKey).requestFocus(),
                        onPressed: () => _setReordering(true),
                      ),
                    ],
                  ],
                ),
          children: const [],
          expanded: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: 584 * hig,
                      child: TvCinemaLibraryPane(
                        child: _reordering
                            ? _TvLibraryReorderList(
                                libraries: ordered,
                                hiddenKeys: hiddenKeys,
                                counts: _counts,
                                nodes: _nodes,
                                onFocused: _selectLibrary,
                                onExitUp: () => _reorderNode.requestFocus(),
                                onReorder: (reordered) =>
                                    context.read<LibrariesProvider>().updateLibraryOrder(reordered),
                              )
                            : _LibraryRowsScroll(
                                padding: EdgeInsets.all(8 * hig),
                                children: [
                                  for (final key in groups.serverOrder) ...[
                                    Padding(
                                      padding: EdgeInsets.fromLTRB(22 * hig, 16 * hig, 22 * hig, 20 * hig),
                                      child: Text(
                                        (groups.byServer[key]!.first.serverName ?? t.libraries.fallbackTitle)
                                            .toUpperCase(),
                                        style: TextStyle(
                                          fontSize: 22 * hig,
                                          letterSpacing: 2 * hig,
                                          color: tokens(context).textMuted,
                                        ),
                                      ),
                                    ),
                                    for (final library in groups.byServer[key]!)
                                      Padding(
                                        key: ValueKey(library.globalKey),
                                        padding: EdgeInsets.only(bottom: 12 * hig),
                                        child: TvCinemaLibraryRow(
                                          key: ValueKey(library.globalKey),
                                          library: library,
                                          count: _counts[library.globalKey],
                                          hidden: hiddenKeys.contains(library.globalKey),
                                          selected: library.globalKey == selected.globalKey,
                                          moving: false,
                                          focusNode: _nodes.get(library.globalKey, debugLabel: library.globalKey),
                                          onFocusChange: (focused) {
                                            if (focused) _selectLibrary(library.globalKey);
                                          },
                                          onNavigateUp: () {
                                            final index = ordered.indexOf(library);
                                            if (index == 0) {
                                              _refreshAllNode.requestFocus();
                                            } else {
                                              _nodes.get(ordered[index - 1].globalKey).requestFocus();
                                            }
                                          },
                                          onNavigateDown: () {
                                            final index = ordered.indexOf(library);
                                            if (index + 1 < ordered.length)
                                              _nodes.get(ordered[index + 1].globalKey).requestFocus();
                                          },
                                          onPressed: () => _openActionSheet(
                                            library,
                                            isHidden: hiddenKeys.contains(library.globalKey),
                                          ),
                                        ),
                                      ),
                                  ],
                                ],
                              ),
                      ),
                    ),
                    SizedBox(width: 90 * hig),
                    Expanded(
                      child: TvCinemaLibrarySummary(
                        library: selected,
                        count: _counts[selected.globalKey],
                        hidden: hiddenKeys.contains(selected.globalKey),
                        reordering: _reordering,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 20 * hig),
              Row(
                children: [
                  Icon(Symbols.check_rounded, size: 25 * hig, color: tokens(context).textMuted),
                  SizedBox(width: 16 * hig),
                  Expanded(
                    child: Text(
                      _reordering ? t.libraries.cinemaReorderHint : t.libraries.cinemaOptionsHint,
                      style: TextStyle(fontSize: 25 * hig, color: tokens(context).textMuted),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String? _firstRowKey(LibraryServerGroups groups) {
    for (final serverKey in groups.serverOrder) {
      final libs = groups.byServer[serverKey]!;
      if (libs.isNotEmpty) return libs.first.globalKey;
    }
    return null;
  }
}

/// A flat, movable list of every library (mockup 27 C). Movement is clamped to
/// the library's own server group — the numbering shown is a position within
/// that group, and letting a row cross into another server's block would make
/// that number lie.
class _TvLibraryReorderList extends StatefulWidget {
  const _TvLibraryReorderList({
    required this.libraries,
    required this.hiddenKeys,
    required this.counts,
    required this.onFocused,
    required this.nodes,
    required this.onReorder,
    required this.onExitUp,
  });

  final List<MediaLibrary> libraries;
  final Set<String> hiddenKeys;
  final Map<String, int> counts;
  final ValueChanged<String> onFocused;
  final FocusMemoryTracker nodes;
  final ValueChanged<List<MediaLibrary>> onReorder;
  final VoidCallback onExitUp;

  @override
  State<_TvLibraryReorderList> createState() => _TvLibraryReorderListState();
}

class _TvLibraryReorderListState extends State<_TvLibraryReorderList> {
  late List<MediaLibrary> _order = List.of(widget.libraries);
  String? _movingKey;

  @override
  void didUpdateWidget(_TvLibraryReorderList oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The provider is the source of truth; a move outside this list (another
    // session, a profile switch) must not leave this screen showing a stale
    // order. A move made *by* this list already matches by the time this runs.
    if (!listEquals(oldWidget.libraries, widget.libraries)) {
      _order = List.of(widget.libraries);
      if (!_order.any((library) => library.globalKey == _movingKey)) _movingKey = null;
    }
  }

  ({int start, int end}) _groupBounds(int index) {
    final serverId = _order[index].serverId;
    var start = index, end = index;
    while (start > 0 && _order[start - 1].serverId == serverId) {
      start--;
    }
    while (end < _order.length - 1 && _order[end + 1].serverId == serverId) {
      end++;
    }
    return (start: start, end: end);
  }

  void _move(int index, int delta) {
    final bounds = _groupBounds(index);
    final target = index + delta;
    if (target < bounds.start || target > bounds.end) return;
    setState(() {
      final item = _order.removeAt(index);
      _order.insert(target, item);
      _movingKey = item.globalKey;
    });
    widget.onReorder(_order);
  }

  @override
  Widget build(BuildContext context) {
    final groups = groupLibrariesByFirstAppearance(_order);
    return _LibraryRowsScroll(
      padding: EdgeInsets.all(8 * TvHig.of(context)),
      children: [
        for (final serverKey in groups.serverOrder) ...[
          TvPageGroupLabel(groups.byServer[serverKey]!.first.serverName ?? ''),
          for (final library in groups.byServer[serverKey]!) _row(library),
        ],
      ],
    );
  }

  Widget _row(MediaLibrary library) {
    final index = _order.indexOf(library);
    final position = _order.sublist(_groupBounds(index).start, index).length + 1;
    final isHidden = widget.hiddenKeys.contains(library.globalKey);
    final isMoving = _movingKey == library.globalKey;
    return Padding(
      key: ValueKey(library.globalKey),
      padding: const EdgeInsets.only(bottom: 8),
      child: TvCinemaLibraryRow(
        key: ValueKey(library.globalKey),
        library: library,
        count: widget.counts[library.globalKey],
        hidden: isHidden,
        selected: widget.nodes.lastFocusedKey == library.globalKey,
        moving: isMoving,
        position: position,
        onFocusChange: (focused) {
          if (focused) widget.onFocused(library.globalKey);
        },
        focusNode: widget.nodes.get(library.globalKey, debugLabel: library.globalKey),
        onNavigateUp: isMoving ? () => _move(index, -1) : () => _focusNeighbour(index, -1),
        onNavigateDown: isMoving ? () => _move(index, 1) : () => _focusNeighbour(index, 1),
        onPressed: () => setState(() => _movingKey = isMoving ? null : library.globalKey),
      ),
    );
  }

  void _focusNeighbour(int index, int delta) {
    final target = index + delta;
    if (target < 0) {
      widget.onExitUp();
      return;
    }
    if (target >= _order.length) return;
    widget.nodes.get(_order[target].globalKey).requestFocus();
  }
}

/// Management rows have always remained mounted (LIB7). Unlike the media
/// catalog, these rows have no posters or decodes. Keeping that contract in
/// the bounded pane lets explicit library selection and focus recovery reveal
/// any stable node, including rows outside the current viewport.
class _LibraryRowsScroll extends StatelessWidget {
  const _LibraryRowsScroll({required this.padding, required this.children});
  final EdgeInsetsGeometry padding;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: padding,
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
  );
}
