/// CAT5: the catalog's controls live in a collapsible rail left of the grid
/// (DEC-093, mockup 28 D1/D2), not in a cluster right of the page heading.
///
/// ## The negative control DEC-093 asks for
///
/// "Een widgettest die Alle films pompt met de focus op kolom 0 en eist dat
/// LEFT de rail opent met de focus op Bronnen, dat RIGHT hem sluit met de focus
/// terug op dezelfde kaart, en dat de kop geen focusbare actie meer draagt."
/// Those are the first three tests below, and on the pre-CAT5 code all three
/// are red: LEFT off column 0 handed focus to the shell, RIGHT did nothing, and
/// the heading carried three focusable capsules.
///
/// It drives the real `TvMoviesScreen` (the wrapper that names the page) over
/// the real `TvUnifiedCatalogScreen`, `TvCatalogFilterRail` and
/// `TvUnifiedMediaGrid`, for the reason `tv_unified_catalog_focus_test.dart`
/// gives: a reconstruction of the traversal would only prove the
/// reconstruction. Focus assertions read the production nodes' own
/// `debugLabel`s.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/focus/focusable_wrapper.dart';
import 'package:pleya/focus/input_mode_tracker.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/library_query.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_library.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/media/server_capabilities.dart';
import 'package:pleya/navigation/main_screen_scope.dart';
import 'package:pleya/providers/hidden_libraries_provider.dart';
import 'package:pleya/providers/libraries_provider.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/providers/unified_catalogs.dart';
import 'package:pleya/screens/tv/tv_movies_screen.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/services/unified_catalog/unified_catalog_filters.dart';
import 'package:pleya/services/unified_catalog/unified_catalog_query_store.dart';
import 'package:pleya/services/storage_service.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/utils/external_ids.dart';
import 'package:pleya/utils/media_server_http_client.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/widgets/tv/tv_catalog_side_panel.dart';
import 'package:pleya/widgets/tv/tv_catalog_header_bar.dart';
import 'package:pleya/widgets/tv/tv_unified_media_card.dart';
import 'package:pleya/widgets/tv/tv_unified_media_grid.dart';
import 'package:provider/provider.dart';

import '../../test_helpers/prefs.dart';

/// One library that answers immediately, with enough titles that the first row
/// is a row at both column counts the rail switches between.
class _FakeLibraryClient implements MediaServerClient {
  _FakeLibraryClient(this.id, {required this.items, this.alwaysFails = false});

  final String id;

  /// Mutable, so a test can take the catalog's content away underneath an open
  /// rail and reach the state that has no grid *and* nothing for the focus
  /// scope to fall back on.
  List<MediaItem> items;

  /// Every page fetch throws, which is how the page reaches the state that has
  /// a Retry and no grid at all (CAT6).
  final bool alwaysFails;

  @override
  ServerId get serverId => ServerId(id);

  @override
  String? get serverName => id;

  @override
  MediaBackend get backend => MediaBackend.plex;

  @override
  ServerCapabilities get capabilities => ServerCapabilities.plex;

  @override
  Future<LibraryPage<MediaItem>> fetchLibraryPagedContent(
    String libraryId, {
    required LibraryQuery query,
    MediaKind? libraryKind,
    AbortController? abort,
  }) async {
    if (alwaysFails) throw StateError('library unavailable');
    final end = (query.offset + query.limit).clamp(0, items.length);
    final slice = query.offset >= items.length ? const <MediaItem>[] : items.sublist(query.offset, end);
    return LibraryPage<MediaItem>(items: slice, totalCount: items.length, offset: query.offset);
  }

  @override
  Future<ExternalIds> fetchExternalIds(String itemId) async => const ExternalIds();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

MediaItem _item(String id, {required String title}) =>
    MediaItem(id: id, backend: MediaBackend.plex, kind: MediaKind.movie, title: title, serverId: 'nas');

class _Harness {
  _Harness({bool failing = false}) {
    client = _FakeLibraryClient(
      'nas',
      items: [for (var i = 0; i < 18; i++) _item('i$i', title: 'Film $i')],
      alwaysFails: failing,
    );
    manager = MultiServerManager()..debugRegisterClientForTesting(client);
    multiServer = MultiServerProvider(manager, DataAggregationService(manager));
    libraries = LibrariesProvider()
      ..debugSetLibraries([
        MediaLibrary(
          id: '1',
          backend: MediaBackend.plex,
          title: 'Films 4K',
          kind: MediaKind.movie,
          serverId: 'nas',
          serverName: 'NAS',
        ),
      ]);
    hiddenLibraries = HiddenLibrariesProvider();
    catalogs = UnifiedCatalogs(multiServer: multiServer, libraries: libraries, hiddenLibraries: hiddenLibraries);
  }

  late final _FakeLibraryClient client;
  late final MultiServerManager manager;
  late final MultiServerProvider multiServer;
  late final LibrariesProvider libraries;
  late final HiddenLibrariesProvider hiddenLibraries;
  late final UnifiedCatalogs catalogs;

  int sidebarFocusCalls = 0;

  /// Menu presses that got past the screen, which is what the shell's back
  /// chain and a nested route's pop both live on.
  int backPressesReachingTheShell = 0;

  void dispose() {
    catalogs.dispose();
    hiddenLibraries.dispose();
    libraries.dispose();
    multiServer.dispose();
  }
}

void main() {
  setUpAll(() => TvDetectionService.debugSetAppleTVOverride(true));
  tearDownAll(() => TvDetectionService.debugSetAppleTVOverride(null));

  setUp(() async {
    resetSharedPreferencesForTest();
    SettingsService.resetForTesting();
    await SettingsService.getInstance();
    await StorageService.getInstance();
  });

  Future<_Harness> pump(WidgetTester tester, {Size surfaceSize = const Size(1280, 720), bool failing = false}) async {
    tester.view.physicalSize = surfaceSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final harness = _Harness(failing: failing);
    addTearDown(harness.dispose);

    await tester.pumpWidget(
      TranslationProvider(
        child: MultiProvider(
          providers: [
            ChangeNotifierProvider<MultiServerProvider>.value(value: harness.multiServer),
            Provider<UnifiedCatalogs>.value(value: harness.catalogs),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: monoTheme(dark: true),
            home: InputModeTracker(
              child: MainScreenFocusScope(
                focusSidebar: () => harness.sidebarFocusCalls++,
                focusContent: () {},
                isSidebarFocused: false,
                sideNavigationWidth: 0,
                // Stands in for whatever owns Back above this screen: the
                // shell's own chain on a destination root, the nested route
                // when the catalog was pushed from an "Alle N" tile. It only
                // counts, so a press that never reaches it is visible.
                child: Focus(
                  onKeyEvent: (node, event) {
                    if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.escape) {
                      harness.backPressesReachingTheShell++;
                    }
                    return KeyEventResult.ignored;
                  },
                  child: const Scaffold(body: TvMoviesScreen()),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return harness;
  }

  String? focusedLabel() => FocusManager.instance.primaryFocus?.debugLabel;

  /// Whether the remote is on a row of the side panel.
  bool inPanel() =>
      FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<TvCatalogSidePanel>() != null;

  /// The Retry button's own node, asked of the tree: it is built with an
  /// internal node, so there is no name to look it up by.
  FocusNode retryFocus(WidgetTester tester) =>
      Focus.maybeOf(tester.element(find.text(t.common.retry).first), scopeOk: true)!;

  void focusGrid(WidgetTester tester) =>
      tester.state<TvUnifiedMediaGridState>(find.byType(TvUnifiedMediaGrid)).focusGrid();

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  /// How many cards the top row holds, read off the rendered card rects rather
  /// than off the column resolver, because the point is what the viewer sees.
  int renderedColumns(WidgetTester tester) {
    final rects = tester
        .widgetList<TvUnifiedMediaCard>(find.byType(TvUnifiedMediaCard))
        .map((card) => tester.getTopLeft(find.byWidget(card)).dy)
        .toList();
    if (rects.isEmpty) return 0;
    final firstRowTop = rects.first;
    return rects.where((dy) => (dy - firstRowTop).abs() < 0.5).length;
  }

  // ---------------------------------------------------------------------------
  // DEC-093's three requirements
  // ---------------------------------------------------------------------------

  /// The label of the panel row the remote is on, read off the tree.
  String? focusedRowLabel() {
    String? label;
    void visit(Element element) {
      if (label != null) return;
      final widget = element.widget;
      if (widget is Text && widget.data != null) {
        label = widget.data;
        return;
      }
      element.visitChildren(visit);
    }

    FocusManager.instance.primaryFocus?.context?.visitChildElements(visit);
    return label;
  }

  testWidgets('CAT5: LEFT from column 0 opens the rail with the focus on Bronnen', (tester) async {
    await pump(tester);

    focusGrid(tester);
    await tester.pumpAndSettle();
    expect(focusedLabel(), startsWith('TvUnifiedCard('), reason: 'sanity: the remote starts on a card');
    expect(find.byType(TvCatalogSidePanel), findsNothing, reason: 'the rail starts collapsed');

    await press(tester, LogicalKeyboardKey.arrowLeft);

    expect(find.byType(TvCatalogSidePanel), findsOneWidget, reason: 'LEFT off column 0 opens the rail');
    expect(inPanel(), isTrue, reason: 'the rail opens with the focus on Bronnen');
    expect(focusedRowLabel(), t.unifiedCatalog.rail.sources);
  });

  testWidgets('CAT5: RIGHT closes the rail and the focus returns to the same card', (tester) async {
    await pump(tester);

    focusGrid(tester);
    await tester.pumpAndSettle();
    // One row down, so "the same card" is not the card `focusGrid`'s own
    // fallback would land on anyway, and still column 0, where LEFT opens the
    // rail. It is also the card whose column changes when the grid re-columns
    // from six to five underneath the open rail.
    await press(tester, LogicalKeyboardKey.arrowDown);
    final card = focusedLabel();
    expect(card, startsWith('TvUnifiedCard('));

    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(inPanel(), isTrue);

    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(find.byType(TvCatalogSidePanel), findsNothing, reason: 'RIGHT collapses the rail again');
    expect(focusedLabel(), card, reason: 'the focus returns to the card the rail was opened from');
  });

  // CAT6, and what these two pin is that it does *not* happen. `_closeRail`
  // hands the ring to the grid, and the three states that have no grid never
  // built one, so that request really is a silent no-op there — the review that
  // read the code was right about the mechanism. The outcome is still correct,
  // twice over: the empty state autofocuses its own action when it replaces the
  // grid, and the focus scope restores the child it had before the rail opened.
  // These tests exist because both of those are somebody else's behaviour. Take
  // the autofocus off the empty state, or change how the scope recovers, and
  // the ring lands nowhere with nothing in `_closeRail` to catch it.
  testWidgets('CAT6: the grid disappearing under an open rail does not leave the ring in it', (tester) async {
    final harness = await pump(tester);

    focusGrid(tester);
    await tester.pumpAndSettle();
    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(inPanel(), isTrue);

    // The card the scope would otherwise fall back on is gone by the time the
    // rail closes, so nothing implicit can rescue the ring here.
    harness.client.items = const [];
    await harness.catalogs.movies.refresh();
    await tester.pumpAndSettle();
    expect(find.byType(TvUnifiedMediaGrid), findsNothing);

    await press(tester, LogicalKeyboardKey.arrowRight);

    expect(find.byType(TvCatalogSidePanel), findsNothing);
    expect(
      FocusManager.instance.primaryFocus?.context,
      isNotNull,
      reason: 'the ring is on something that is actually on screen',
    );
    expect(inPanel(), isFalse, reason: 'and not in the panel that just closed');
  });

  testWidgets('CAT6: closing the rail from a gridless state hands the ring back to its action', (tester) async {
    await pump(tester, failing: true);

    expect(find.byType(TvUnifiedMediaGrid), findsNothing, reason: 'sanity: the failed page has no grid');
    expect(find.text(t.common.retry), findsOneWidget);
    expect(retryFocus(tester).hasPrimaryFocus, isTrue, reason: 'the state focuses its own action on arrival');

    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(find.byType(TvCatalogSidePanel), findsOneWidget);
    expect(inPanel(), isTrue);

    await press(tester, LogicalKeyboardKey.arrowRight);

    expect(find.byType(TvCatalogSidePanel), findsNothing, reason: 'RIGHT collapses the rail again');
    expect(retryFocus(tester).hasPrimaryFocus, isTrue, reason: 'and the ring is on the page, not in the closed rail');
  });

  testWidgets('CAT5: the page heading carries no focusable action any more', (tester) async {
    await pump(tester);

    expect(find.byType(TvCatalogHeaderBar), findsOneWidget, reason: 'sanity: the heading is still drawn');
    expect(
      find.descendant(of: find.byType(TvCatalogHeaderBar), matching: find.byType(FocusableWrapper)),
      findsNothing,
      reason: 'DEC-093: Bronnen, Filters en Sortering left the heading for the rail',
    );
  });

  // ---------------------------------------------------------------------------
  // The rest of the rail's contract
  // ---------------------------------------------------------------------------

  testWidgets('CAT5: Menu closes the rail the way RIGHT does', (tester) async {
    await pump(tester);

    focusGrid(tester);
    await tester.pumpAndSettle();
    final card = focusedLabel();

    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(find.byType(TvCatalogSidePanel), findsOneWidget);

    await press(tester, LogicalKeyboardKey.escape);
    expect(find.byType(TvCatalogSidePanel), findsNothing);
    expect(focusedLabel(), card);
  });

  // CAT17: the two ways back into a rail that is standing open with the ring
  // somewhere else. That state is reachable, since a panel closing over a
  // re-paged grid is what put the viewer there on hardware, and before these
  // two it was
  // terminal: LEFT called `_openRail`, which returned on its own `_railExpanded`
  // guard without moving anything, and a card carries no Menu of its own.
  testWidgets('CAT17: LEFT from column 0 re-enters a rail that is already open', (tester) async {
    await pump(tester);

    focusGrid(tester);
    await tester.pumpAndSettle();
    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(find.byType(TvCatalogSidePanel), findsOneWidget);

    // The ring back on a card with the rail left standing, which is where the
    // grid used to drop it after a sort.
    focusGrid(tester);
    await tester.pumpAndSettle();
    expect(focusedLabel(), startsWith('TvUnifiedCard('));
    expect(find.byType(TvCatalogSidePanel), findsOneWidget, reason: 'the rail is still open behind it');

    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(inPanel(), isTrue, reason: 'LEFT reaches the open rail instead of doing nothing');
    expect(find.byType(TvCatalogSidePanel), findsOneWidget);
  });

  testWidgets('CAT17: Menu on a card closes a rail that is standing open', (tester) async {
    await pump(tester);

    focusGrid(tester);
    await tester.pumpAndSettle();
    await press(tester, LogicalKeyboardKey.arrowLeft);
    focusGrid(tester);
    await tester.pumpAndSettle();
    final card = focusedLabel();
    expect(find.byType(TvCatalogSidePanel), findsOneWidget);

    await press(tester, LogicalKeyboardKey.escape);
    expect(find.byType(TvCatalogSidePanel), findsNothing, reason: 'the open surface takes the press first');
    expect(focusedLabel(), card, reason: 'and the ring stays where it was');
  });

  // CAT17's other half, and the one an independent review asked for: binding
  // Menu on a card must not take the press away from whatever owns Back above
  // this screen. It does not, because the binding is conditional. With the rail
  // closed the card offers no `onBack` at all, so `FocusableWrapper` falls
  // through and the press travels; with the rail open the press is spent on the
  // rail, and the next one travels. That is the same peel the player panel does
  // per DEC-107, one layer per press.
  testWidgets('CAT17: Menu peels the rail first and reaches the shell on the next press', (tester) async {
    final harness = await pump(tester);

    focusGrid(tester);
    await tester.pumpAndSettle();
    expect(harness.backPressesReachingTheShell, 0, reason: 'sanity: nothing has pressed Menu yet');

    await press(tester, LogicalKeyboardKey.arrowLeft);
    focusGrid(tester);
    await tester.pumpAndSettle();
    expect(find.byType(TvCatalogSidePanel), findsOneWidget);

    await press(tester, LogicalKeyboardKey.escape);
    expect(find.byType(TvCatalogSidePanel), findsNothing, reason: 'press one closes the rail');
    expect(harness.backPressesReachingTheShell, 0, reason: 'and is spent there, not passed on as well');

    await press(tester, LogicalKeyboardKey.escape);
    expect(harness.backPressesReachingTheShell, 1, reason: 'press two travels, so the chain above is intact');
  });

  // F1 (22 December 2026): this route had a rail of three rows whose first row
  // left upwards for the top navigation. The panel over the grid is a surface
  // of its own, as on Alle films: it is left with RIGHT or Menu.
  testWidgets('UP and DOWN walk Sources, Filters and Sort', (tester) async {
    await pump(tester);

    focusGrid(tester);
    await tester.pumpAndSettle();
    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(focusedRowLabel(), t.unifiedCatalog.rail.sources);
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(focusedRowLabel(), t.unifiedCatalog.filters.title);
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(focusedRowLabel(), t.unifiedCatalog.sort.title);
    await press(tester, LogicalKeyboardKey.arrowUp);
    expect(focusedRowLabel(), t.unifiedCatalog.filters.title);
  });

  testWidgets('the open panel stands inside the window at 1920x1080', (tester) async {
    await pump(tester, surfaceSize: const Size(1920, 1080));

    focusGrid(tester);
    await tester.pumpAndSettle();
    await press(tester, LogicalKeyboardKey.arrowLeft);

    final panel = tester.getRect(find.byType(TvCatalogSidePanel));
    expect(panel.left, greaterThanOrEqualTo(0));
    expect(panel.top, greaterThanOrEqualTo(0));
    expect(panel.bottom, lessThanOrEqualTo(1080));
  });

  testWidgets('UP at the top of the panel stays in the panel', (tester) async {
    final harness = await pump(tester);

    focusGrid(tester);
    await tester.pumpAndSettle();
    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(inPanel(), isTrue);

    await press(tester, LogicalKeyboardKey.arrowUp);
    expect(inPanel(), isTrue, reason: 'the ring has not left the panel');
    expect(find.byType(TvCatalogSidePanel), findsOneWidget);
    expect(harness.sidebarFocusCalls, 0);
  });

  testWidgets('CAT5: UP from the first grid row reaches the top navigation, the heading no longer catching it', (
    tester,
  ) async {
    final harness = await pump(tester);

    focusGrid(tester);
    await tester.pumpAndSettle();
    await press(tester, LogicalKeyboardKey.arrowUp);

    expect(harness.sidebarFocusCalls, 1);
  });

  testWidgets('a stored filter can be cleared from the panel, and the ring lands on a card', (tester) async {
    await UnifiedCatalogQueryStore.write(
      MediaKind.movie,
      const UnifiedCatalogPreferences(
        filters: UnifiedCatalogFilterSelection(watchState: UnifiedWatchFilter.unwatched),
        sort: UnifiedCatalogSort.titleAsc,
      ),
    );
    await pump(tester);

    focusGrid(tester);
    await tester.pumpAndSettle();
    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(find.text(t.unifiedCatalog.states.clearFilters), findsOneWidget);
    // Sources, Filters, Sort, Jump to, then Wissen.
    for (var i = 0; i < 4; i++) {
      await press(tester, LogicalKeyboardKey.arrowDown);
    }
    await press(tester, LogicalKeyboardKey.select);

    // The choice writes the store without waiting for it.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    final stored = await tester.runAsync(() => UnifiedCatalogQueryStore.read(MediaKind.movie));
    expect(stored!.filters.isEmpty, isTrue);
    expect(find.byType(TvCatalogSidePanel), findsNothing, reason: 'a choice closes the panel');
    expect(focusedLabel(), startsWith('TvUnifiedCard('));
  });

  // The rail used to cost a column while it stood open; the panel stands over
  // the grid, so the wall does not re-column under it.
  testWidgets('six columns with the panel closed and with it open', (tester) async {
    await pump(tester);

    focusGrid(tester);
    await tester.pumpAndSettle();
    expect(renderedColumns(tester), 6);

    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(renderedColumns(tester), 6);
  });

  testWidgets('the panel fits the 1280x918 scale floor of CAT1 without an overflow', (tester) async {
    await pump(tester, surfaceSize: const Size(1280, 918));

    focusGrid(tester);
    await tester.pumpAndSettle();
    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(find.byType(TvCatalogSidePanel), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
