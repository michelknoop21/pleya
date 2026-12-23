/// ROW1 / [DEC-100](../../../docs/DECISIONS.md#dec-100): a Home row the viewer
/// defined themselves, out of a saved filter.
///
/// This file is the negative control the decision asked for, and it was
/// written before any of the production code existed: a `TvContentFeed` fed a
/// profile that already has one saved row must draw that row between the fixed
/// rows and the backend hubs, with Verder kijken still first and the billboard
/// untouched. On the code as it stood it failed on the assertion — the feed
/// drew Verder kijken, Recent uitgebracht and the hub, and nothing else — not
/// on a missing symbol.
///
/// The setup is deliberately storage-level. A saved row is a *preference*, and
/// the case worth proving is a profile that already had one before this
/// process started, so the fixture writes what an earlier session would have
/// left behind and lets the provider read it back. That also kept the
/// assertions stable across the build: the only line that changed after the
/// feature landed was the provider registration in [boot], never an
/// expectation.
///
/// What the merge does here is real. The fake client answers
/// `fetchLibraryPagedContent` the way a backend does, so the row's content
/// comes out of the same k-way merge and identity pipeline as the catalog's
/// own — a row filled from a hand-built list of groups would prove the layout
/// and nothing about the filter.
library;

import 'dart:convert';
import 'dart:async';
import 'package:pleya/widgets/tv/tv_catalog_filter_rail_rows.dart';
import 'package:pleya/widgets/tv/tv_catalog_side_panel.dart';
import 'package:pleya/services/unified_catalog/unified_catalog_query.dart';
import 'package:pleya/widgets/tv/tv_catalog_sort_fields.dart';
import 'package:pleya/services/unified_catalog/home_custom_row_loader.dart';
import 'package:pleya/widgets/tv/tv_panel_primitives.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/screens/settings/library_home_rows.dart';
import 'package:pleya/focus/dpad_navigator.dart';
import 'package:pleya/focus/input_mode_tracker.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/library_query.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_hub.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_library.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/media/server_capabilities.dart';
import 'package:pleya/utils/media_server_http_client.dart';
import 'package:pleya/providers/discover_provider.dart';
import 'package:pleya/providers/hidden_libraries_provider.dart';
import 'package:pleya/providers/home_custom_rows_provider.dart';
import 'package:pleya/providers/home_layout_provider.dart';
import 'package:pleya/providers/libraries_provider.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/providers/offline_mode_provider.dart';
import 'package:pleya/providers/tv_home_projection_provider.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/unified_catalog/home_custom_row.dart';
import 'package:pleya/services/unified_catalog/unified_catalog_filters.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/widgets/tv/tv_content_feed.dart';
import 'package:pleya/widgets/tv/tv_content_row.dart';
import 'package:pleya/widgets/tv/tv_home_customize_footer.dart';
import 'package:pleya/widgets/tv/tv_home_customize_panel.dart';
import 'package:pleya/widgets/tv/tv_home_row_tiles.dart';
import 'package:pleya/widgets/tv/tv_home_row_wizard.dart';
import 'package:pleya/widgets/overlay_sheet.dart';
import 'package:provider/provider.dart';

import '../../test_helpers/golden.dart';
import '../../test_helpers/prefs.dart';

MediaItem _film(String id, {required String title, String genre = 'Science fiction', bool watched = false}) =>
    MediaItem(
      id: id,
      backend: MediaBackend.plex,
      kind: MediaKind.movie,
      title: title,
      year: 2024,
      genres: [genre],
      viewCount: watched ? 1 : 0,
      durationMs: 100 * 60 * 1000,
      serverId: 'nas',
      serverName: 'NAS',
      summary: '$title has enough prose for the rail context block.',
    );

MediaItem _episode(String id, {required String show}) => MediaItem(
  id: id,
  backend: MediaBackend.plex,
  kind: MediaKind.episode,
  title: 'Episode 1',
  grandparentTitle: show,
  grandparentId: 'show-$show',
  parentIndex: 1,
  index: 1,
  durationMs: 45 * 60 * 1000,
  viewOffsetMs: 10 * 60 * 1000,
  serverId: 'nas',
  serverName: 'NAS',
);

MediaHub _hub(String id, String title, List<MediaItem> items) => MediaHub(
  id: id,
  identifier: id,
  title: title,
  type: 'movie',
  items: items,
  size: items.length,
  serverId: 'nas',
  serverName: 'NAS',
);

class _FakeAggregation extends DataAggregationService {
  _FakeAggregation(super.serverManager);

  List<MediaItem> onDeck = const [];
  List<MediaHub> hubs = const [];
  List<MediaItem> latestMovies = const [];

  @override
  Future<OnDeckAggregationResult> getOnDeckFromAllServers({
    int? limit,
    Set<String>? hiddenLibraryKeys,
    Set<String>? serverIds,
  }) async => (items: onDeck, succeededServerIds: const {'nas'});

  @override
  Future<HubAggregationResult> getHubsFromAllServers({
    int? limit,
    Set<String>? hiddenLibraryKeys,
    bool useGlobalHubs = true,
    bool includePlaybackHubs = true,
    Set<String>? serverIds,
  }) async => (hubs: hubs, succeededServerIds: const {'nas'});

  @override
  Future<OnDeckAggregationResult> getLatestMoviesFromAllServers({
    int? limit,
    Set<String>? hiddenLibraryKeys,
    Set<String>? serverIds,
  }) async => (items: latestMovies, succeededServerIds: const {'nas'});
}

/// A backend that pages one library and honours the two item predicates the
/// saved filter can carry, so "the row shows what the filter asked for" is a
/// statement about the merge and not about the fixture.
class _FakeClient implements MediaServerClient {
  _FakeClient(this.catalog);

  final List<MediaItem> catalog;

  /// Every query the merge sent, so a test can prove the saved sort and the
  /// saved genre reached the wire rather than being applied afterwards.
  final List<LibraryQuery> queries = [];
  Completer<void>? loadGate;
  bool failLoad = false;

  @override
  final ServerId serverId = ServerId('nas');

  @override
  String? get serverName => 'NAS';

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
    queries.add(query);
    if (loadGate != null) await loadGate!.future;
    if (failLoad) throw StateError('controlled catalog failure');
    final genres = query.genres;
    var items = catalog.where((item) {
      if (genres != null && genres.isNotEmpty && !genres.any((g) => item.genres?.contains(g) ?? false)) return false;
      if (query.includeWatched == false && (item.viewCount ?? 0) > 0) return false;
      return true;
    }).toList();
    items.sort((a, b) => (a.title ?? '').compareTo(b.title ?? ''));
    if (query.sort?.direction == LibrarySortDirection.descending) items = items.reversed.toList();
    final page = items.skip(query.offset).take(query.limit).toList();
    return LibraryPage(items: page, totalCount: items.length, offset: query.offset);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(() async {
    await loadAppFontsForGoldens();
    TvDetectionService.debugSetAppleTVOverride(true);
  });

  tearDownAll(() => TvDetectionService.debugSetAppleTVOverride(null));

  late HomeLayoutProvider layout;
  late _FakeClient client;
  late HiddenLibrariesProvider hiddenLibraries;
  late LibrariesProvider libraries;

  /// The saved row an earlier session left behind, in the shape
  /// `HomeCustomRow.toJson` writes.
  String savedRowJson({
    String id = 'r1',
    String name = 'Nieuwe sci-fi',
    String kind = 'movie',
    Map<String, dynamic> query = const {
      'sort': 'titleAsc',
      'genres': ['Science fiction'],
      'watch': 'unwatched',
    },
  }) => jsonEncode({'id': id, 'kind': kind, 'name': name, 'query': query});

  /// [barren] gives the profile a Home with nothing on it: no Verder kijken, no
  /// recent films, no hubs. That is the state a removed or offline server
  /// leaves behind, and the one ROW1j is about.
  Future<void> boot(
    WidgetTester tester, {
    List<String> savedRows = const [],
    List<MediaItem>? catalog,
    bool barren = false,
    bool continueWatchingOnly = false,
    List<MediaHub>? hubs,
    Widget? body,
    bool overlayHost = false,
  }) async {
    // StorageService stores a string list as one JSON string, so the fixture
    // writes exactly what an earlier session would have left in that key.
    resetSharedPreferencesForTest(initialAsync: {if (savedRows.isNotEmpty) 'home_custom_rows': jsonEncode(savedRows)});
    SettingsService.resetForTesting();
    await SettingsService.getInstance();
    LocaleSettings.setLocaleSync(AppLocale.en);

    final manager = MultiServerManager();
    client = _FakeClient(
      catalog ??
          [
            _film('m1', title: 'Dune'),
            _film('m2', title: 'Arrival'),
            _film('m3', title: 'Solaris'),
            _film('m4', title: 'Seen It', watched: true),
            _film('m5', title: 'Casablanca', genre: 'Drama'),
          ],
    );
    manager.debugRegisterClientForTesting(client);

    final aggregation = _FakeAggregation(manager);
    if (!barren) {
      aggregation.onDeck = [_episode('e1', show: 'Severance')];
      // Verder kijken is a fixed row and never one of the panel's entries, so
      // leaving it alone is how a Home with a footer but nothing movable is
      // reached.
      if (!continueWatchingOnly) {
        aggregation
          ..latestMovies = [_film('m1', title: 'Dune')]
          ..hubs =
              hubs ??
              [
                _hub('movie.recentlyadded', 'Recently Added', [_film('m5', title: 'Casablanca', genre: 'Drama')]),
              ];
      }
    }
    final multiServer = MultiServerProvider(manager, aggregation);
    hiddenLibraries = HiddenLibrariesProvider();
    libraries = LibrariesProvider()
      ..debugSetLibraries(const [
        MediaLibrary(
          id: 'films',
          backend: MediaBackend.plex,
          title: 'Films',
          kind: MediaKind.movie,
          serverId: 'nas',
          serverName: 'NAS',
        ),
      ]);
    final discover = DiscoverProvider(multiServer, hiddenLibraries, libraries, isProfileBinding: () => false);
    addTearDown(discover.dispose);
    addTearDown(libraries.dispose);
    addTearDown(hiddenLibraries.dispose);
    addTearDown(multiServer.dispose);

    await discover.load();
    final projection = TvHomeProjectionProvider(
      discover: discover,
      multiServer: multiServer,
      continueWatchingTitle: t.discover.continueWatching,
      latestMoviesTitle: t.discover.recentlyReleased,
    );
    addTearDown(projection.dispose);
    for (var i = 0; i < 80 && projection.isProjecting; i++) {
      await Future<void>.value();
    }

    layout = HomeLayoutProvider();
    addTearDown(layout.dispose);
    await layout.ensureInitialized();
    // The one line this file gained after the feature landed. Every assertion
    // below is the one that was red.
    final customRows = HomeCustomRowsProvider(
      layout: layout,
      multiServer: multiServer,
      libraries: libraries,
      hiddenLibraries: hiddenLibraries,
    );
    addTearDown(customRows.dispose);

    setGoldenSurfaceSize(tester);
    final offlineMode = OfflineModeProvider(manager, multiServerProvider: multiServer);
    addTearDown(offlineMode.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<MultiServerProvider>.value(value: multiServer),
          ChangeNotifierProvider<DiscoverProvider>.value(value: discover),
          ChangeNotifierProvider<TvHomeProjectionProvider>.value(value: projection),
          ChangeNotifierProvider<OfflineModeProvider>.value(value: offlineMode),
          ChangeNotifierProvider<HomeLayoutProvider>.value(value: layout),
          ChangeNotifierProvider<HomeCustomRowsProvider>.value(value: customRows),
          ChangeNotifierProvider<LibrariesProvider>.value(value: libraries),
          ChangeNotifierProvider<HiddenLibrariesProvider>.value(value: hiddenLibraries),
        ],
        child: TranslationProvider(
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: monoTheme(dark: true),
            home: InputModeTracker(
              child: overlayHost
                  ? const OverlaySheetHost(child: Scaffold(body: TvContentFeed()))
                  : Scaffold(body: body ?? const TvContentFeed()),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  List<String> rowTitles(WidgetTester tester) =>
      tester.widgetList<TvContentRow>(find.byType(TvContentRow)).map((r) => r.hub.title).toList();

  List<String> cardTitles(WidgetTester tester, String rowTitle) => tester
      .widgetList<TvContentRow>(find.byType(TvContentRow))
      .firstWhere((r) => r.hub.title == rowTitle)
      .hub
      .groups
      .map((g) => g.representativeSource.item.title ?? '')
      .toList();

  FocusNode nodeLabelled(WidgetTester tester, String label) => tester
      .widgetList<Focus>(find.byType(Focus))
      .map((f) => f.focusNode)
      .whereType<FocusNode>()
      .firstWhere((n) => n.debugLabel == label);

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyDownEvent(key);
    await tester.sendKeyUpEvent(key);
    await tester.pump();
    await tester.pump();
  }

  /// Focuses [label]'s control and presses Select on it. `tester.tap` does
  /// nothing on a `FocusableWrapper`, which carries no tap handler.
  Future<void> activateByLabel(WidgetTester tester, String label) async {
    final focus = Focus.maybeOf(tester.element(find.text(label).first), scopeOk: true)!;
    focus.requestFocus();
    await tester.pump();
    SelectKeyUpSuppressor.clearSuppression();
    await press(tester, LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
  }

  Future<void> openPanel(WidgetTester tester) async {
    nodeLabelled(tester, 'tvHomeCustomizeFooter').requestFocus();
    await tester.pump();
    SelectKeyUpSuppressor.clearSuppression();
    await press(tester, LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
  }

  testWidgets('a saved row is drawn between the fixed rows and the backend hubs', (tester) async {
    await boot(tester, savedRows: [savedRowJson()]);

    expect(rowTitles(tester), [
      t.discover.continueWatching,
      'Nieuwe sci-fi',
      t.discover.recentlyReleased,
      'Recently Added',
    ]);
  });

  testWidgets('the saved filter decides the row content', (tester) async {
    await boot(tester, savedRows: [savedRowJson()]);

    // Casablanca is a drama and Seen It is watched, so the genre and the watch
    // filter each have to have excluded one title for this to hold.
    expect(cardTitles(tester, 'Nieuwe sci-fi'), ['Arrival', 'Dune', 'Solaris']);
    expect(client.queries.first.genres, ['Science fiction']);
    expect(client.queries.first.includeWatched, isFalse);
  });

  testWidgets('a profile with no saved rows draws the Home it always drew', (tester) async {
    await boot(tester);

    expect(rowTitles(tester), [t.discover.continueWatching, t.discover.recentlyReleased, 'Recently Added']);
  });

  testWidgets('the footer is the last stop on Home and DOWN off the last row reaches it', (tester) async {
    await boot(tester, savedRows: [savedRowJson()]);

    expect(find.byKey(tvHomeCustomizeFooterKey), findsOneWidget);

    // Down out of the bottom row rather than focusing the footer directly:
    // A1a's whole claim is that it is one DOWN away with no sideways aiming.
    final rows = tester.widgetList<TvContentRow>(find.byType(TvContentRow)).toList();
    final lastRail = rows.last.railKey.currentState!;
    expect(lastRail.focusCurrent(), isTrue, reason: 'the bottom row has to be able to hold the ring first');
    await tester.pump();
    await press(tester, LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();

    expect(nodeLabelled(tester, 'tvHomeCustomizeFooter').hasPrimaryFocus, isTrue);
  });

  // ROW1j. The footer is the only way into the panel from Home, and it lived
  // inside the branch that draws rows. A profile whose servers went away has a
  // Home with nothing on it and, until this, no way at all to reach the rows it
  // had saved: the context-menu entry (A1b) needs a card, and there is none.
  testWidgets('an empty Home still offers the way into the panel', (tester) async {
    await boot(tester, savedRows: [savedRowJson()], barren: true, catalog: const []);

    expect(find.text(t.discover.noContentAvailable), findsOneWidget);
    expect(find.byKey(tvHomeCustomizeFooterKey), findsOneWidget);

    // And it actually opens, which is the whole point of it being there.
    nodeLabelled(tester, 'tvHomeCustomizeFooter').requestFocus();
    await tester.pump();
    SelectKeyUpSuppressor.clearSuppression();
    await press(tester, LogicalKeyboardKey.select);
    await tester.pumpAndSettle();

    expect(find.byKey(tvHomeCustomizePanelKey), findsOneWidget);
  });

  testWidgets('a Home with nothing saved keeps the bare empty state', (tester) async {
    await boot(tester, barren: true, catalog: const []);

    expect(find.text(t.discover.noContentAvailable), findsOneWidget);
    expect(find.byKey(tvHomeCustomizeFooterKey), findsNothing);
  });

  testWidgets('the panel draws the fixed rows locked and every other row movable', (tester) async {
    await boot(tester, savedRows: [savedRowJson()]);
    await openPanel(tester);

    expect(find.byKey(tvHomeCustomizePanelKey), findsOneWidget);
    // Uitgelicht and Verder kijken, with the word that says why they have no
    // buttons. Recent uitgebracht is deliberately not among them (DEC-100 (4)).
    expect(find.text(t.unifiedCatalog.homeRows.featured), findsOneWidget);
    expect(find.text(t.unifiedCatalog.homeRows.alwaysFirst), findsOneWidget);
    expect(find.text(t.unifiedCatalog.homeRows.alwaysSecond), findsOneWidget);
    expect(find.text(t.unifiedCatalog.homeRows.fixed), findsNWidgets(2));

    // An own row offers Edit and Remove; a backend row offers Hide.
    expect(find.text(t.unifiedCatalog.homeRows.edit), findsOneWidget);
    expect(find.text(t.unifiedCatalog.homeRows.remove), findsOneWidget);
    expect(find.text(t.unifiedCatalog.homeRows.hide), findsNWidgets(2));
    expect(find.text(t.unifiedCatalog.homeRows.newRow), findsOneWidget);
  });

  // HOME-R1. One Plex server hands every movie library its own
  // `movie.recentlyadded`, so two panel rows answer to one layout id. The panel
  // keyed its focus nodes by that id, so both rows got the same nodes: the
  // first row's buttons were attached to the second row, and the ring could
  // not reach the first row at all.
  testWidgets('two rows that share a layout id each own their buttons', (tester) async {
    MediaHub sectionHub(String section, String title, MediaItem item) => MediaHub(
      id: '/hubs/sections/$section/recentlyAdded',
      identifier: 'movie.recentlyadded',
      title: title,
      type: 'movie',
      items: [item],
      size: 1,
      serverId: 'nas',
      serverName: 'NAS',
    );
    await boot(
      tester,
      savedRows: [savedRowJson()],
      hubs: [
        sectionHub('1', 'Recently Added in Films', _film('m5', title: 'Casablanca', genre: 'Drama')),
        sectionHub('2', 'Recently Added in Kids', _film('m6', title: 'Moana', genre: 'Animation')),
      ],
    );
    await openPanel(tester);

    String? rowOf(FocusNode? node) =>
        node?.context?.findAncestorWidgetOfExactType<TvHomeEntryRowTile>()?.entry.row.title;

    final twins = tester
        .widgetList<TvHomeEntryRowTile>(find.byType(TvHomeEntryRowTile))
        .where((tile) => tile.entry.row.title.startsWith('Recently Added in'))
        .toList();
    expect(twins, hasLength(2));
    expect(twins[0].entry.layoutIds, twins[1].entry.layoutIds, reason: 'the fixture must reproduce the shared id');

    for (final tile in twins) {
      for (final node in [tile.upNode, tile.downNode, tile.primaryNode]) {
        expect(rowOf(node), tile.entry.row.title, reason: '${node.debugLabel} is attached to another row');
      }
    }

    // DOWN from the first twin's primary action reaches the second twin.
    twins[0].primaryNode.requestFocus();
    await tester.pump();
    expect(rowOf(FocusManager.instance.primaryFocus), 'Recently Added in Films');
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(rowOf(FocusManager.instance.primaryFocus), 'Recently Added in Kids');
  });

  // ROW1e. The panel's grid is the whole navigation: every column steps to the
  // same column one row on, and `_step` clamps to what the target row has. Two
  // of the four columns never got asked, because `TvPanelButton` had no
  // `onNavigateDown` to bind, so DOWN off Verbergen, Bewerken or Verwijderen
  // fell through to Flutter's geometric traversal, which is what the doc
  // comment on these tiles says the grid exists to prevent.
  testWidgets('DOWN off the primary action steps to the next row, not to geometry', (tester) async {
    await boot(tester, savedRows: [savedRowJson()]);
    await openPanel(tester);

    nodeLabelled(tester, 'TvHomeCustomize.#custom:r1#primary').requestFocus();
    await tester.pump();
    await press(tester, LogicalKeyboardKey.arrowDown);

    expect(nodeLabelled(tester, 'TvHomeCustomize.:pleya:home:latest-movies#primary').hasPrimaryFocus, isTrue);
  });

  testWidgets('DOWN off Verwijderen clamps to the column the next row has', (tester) async {
    await boot(tester, savedRows: [savedRowJson()]);
    await openPanel(tester);

    // Only an own row carries Verwijderen, so the row below has no such column
    // and `_step` falls back to its last one.
    nodeLabelled(tester, 'TvHomeCustomize.#custom:r1#remove').requestFocus();
    await tester.pump();
    await press(tester, LogicalKeyboardKey.arrowDown);

    expect(nodeLabelled(tester, 'TvHomeCustomize.:pleya:home:latest-movies#primary').hasPrimaryFocus, isTrue);
  });

  testWidgets('RIGHT off the primary action of a row without Verwijderen goes nowhere', (tester) async {
    await boot(tester, savedRows: [savedRowJson()]);
    await openPanel(tester);

    // Verbergen is the last control on a backend row. Without a stop there,
    // RIGHT walks into the next row's first button.
    final hide = nodeLabelled(tester, 'TvHomeCustomize.:pleya:home:latest-movies#primary');
    hide.requestFocus();
    await tester.pump();
    await press(tester, LogicalKeyboardKey.arrowRight);

    expect(hide.hasPrimaryFocus, isTrue);
  });

  // ROW1m. With nothing movable to give it to, the borrowed node stayed
  // unattached, the overlay fell through to its first focusable descendant and
  // that is Klaar in the header. One Select and the panel was shut again.
  testWidgets('a panel with no movable rows opens on Nieuwe rij, not on Klaar', (tester) async {
    // Only Verder kijken on Home. It is a fixed row, so the panel has the
    // footer to open it and not one movable row inside.
    await boot(tester, continueWatchingOnly: true, catalog: const []);
    await openPanel(tester);

    expect(find.byKey(tvHomeCustomizePanelKey), findsOneWidget);
    expect(
      Focus.maybeOf(tester.element(find.text(t.unifiedCatalog.homeRows.done).first), scopeOk: true)!.hasPrimaryFocus,
      isFalse,
      reason: 'one Select on Klaar closes the panel that was just opened',
    );
    // Asked of the tree rather than by node name: the control that adopts the
    // host's node keeps the host's own debugLabel.
    expect(
      Focus.maybeOf(tester.element(find.text(t.unifiedCatalog.homeRows.newRow).first), scopeOk: true)!.hasPrimaryFocus,
      isTrue,
    );
  });

  testWidgets('opening and closing the panel twice frees the borrowed node exactly once', (tester) async {
    // A double dispose throws, and so does a use after dispose; the second
    // round is what would trip over either (ROW1l).
    await boot(tester, savedRows: [savedRowJson()]);
    await openPanel(tester);
    await activateByLabel(tester, t.unifiedCatalog.homeRows.done);
    await tester.pumpAndSettle();
    await openPanel(tester);
    await activateByLabel(tester, t.unifiedCatalog.homeRows.done);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('moving a row down writes the order and Home follows it', (tester) async {
    await boot(tester, savedRows: [savedRowJson()]);
    await openPanel(tester);

    // The own row is first in the panel, so its "move down" is the first one.
    final down = tester
        .widgetList<Focus>(find.byType(Focus))
        .map((f) => f.focusNode)
        .whereType<FocusNode>()
        .firstWhere((n) => n.debugLabel == 'TvHomeCustomize.#custom:r1#down');
    down.requestFocus();
    await tester.pump();
    SelectKeyUpSuppressor.clearSuppression();
    await press(tester, LogicalKeyboardKey.select);
    await tester.pumpAndSettle();

    expect(layout.order.first, ':pleya:home:latest-movies');
    expect(layout.order[1], '#custom:r1');

    // Closing the panel puts the rows on Home in the order the panel wrote.
    await activateByLabel(tester, t.unifiedCatalog.homeRows.done);
    expect(rowTitles(tester), [
      t.discover.continueWatching,
      t.discover.recentlyReleased,
      'Nieuwe sci-fi',
      'Recently Added',
    ]);
  });

  // ROW1g. The shipped string says a new row "lands directly under Continue
  // Watching", and DEC-100 (5) asks for the same. It did, right up until the
  // viewer moved anything: `move` writes every id into the order, and
  // `applyHomeLayoutToUnifiedRows` ranks an id the order has never seen as
  // `order.length`, which is last.
  testWidgets('a new row lands under Verder kijken even when an order was saved', (tester) async {
    await boot(tester, savedRows: [savedRowJson()]);
    await layout.setOrder([':pleya:home:latest-movies', '#custom:r1']);
    await tester.pumpAndSettle();

    await layout.saveCustomRow(
      const HomeCustomRow(
        id: 'r2',
        kind: MediaKind.movie,
        name: 'Net binnen',
        preferences: UnifiedCatalogPreferences.defaults,
      ),
    );
    await tester.pumpAndSettle();

    expect(rowTitles(tester).take(2), [t.discover.continueWatching, 'Net binnen']);
  });

  testWidgets('editing a row leaves it where the viewer put it', (tester) async {
    await boot(
      tester,
      savedRows: [
        savedRowJson(),
        savedRowJson(id: 'r2', name: 'Net binnen'),
      ],
    );
    await layout.setOrder([':pleya:home:latest-movies', '#custom:r2', '#custom:r1']);
    await tester.pumpAndSettle();

    // Same id, new name: a rename is not a new row and must not jump the queue.
    await layout.saveCustomRow(
      const HomeCustomRow(
        id: 'r2',
        kind: MediaKind.movie,
        name: 'Andere naam',
        preferences: UnifiedCatalogPreferences.defaults,
      ),
    );
    await tester.pumpAndSettle();

    expect(layout.order.first, ':pleya:home:latest-movies');
    expect(layout.order.indexOf('#custom:r2'), 1);
  });

  testWidgets('hiding a backend row takes it off Home and leaves it in the panel', (tester) async {
    await boot(tester, savedRows: [savedRowJson()]);
    await openPanel(tester);

    await activateByLabel(tester, t.unifiedCatalog.homeRows.hide);
    await tester.pumpAndSettle();

    // Still listed, now with the button that brings it back.
    expect(find.text(t.unifiedCatalog.homeRows.show), findsOneWidget);

    await activateByLabel(tester, t.unifiedCatalog.homeRows.done);
    expect(rowTitles(tester), [t.discover.continueWatching, 'Nieuwe sci-fi', 'Recently Added']);
  });

  // ROW1k. `_move` remembers which control the ring belongs on after the list
  // has been rebuilt. Removing had no such answer, so the ring stayed on a node
  // belonging to a row that no longer exists and the remote went quiet.
  testWidgets('removing a row hands the ring to the row that takes its place', (tester) async {
    await boot(tester, savedRows: [savedRowJson()]);
    await openPanel(tester);

    await activateByLabel(tester, t.unifiedCatalog.homeRows.remove);
    await tester.pumpAndSettle();

    // The row below inherits the ring, clamped to the column it actually has:
    // only an own row carries Verwijderen.
    expect(nodeLabelled(tester, 'TvHomeCustomize.:pleya:home:latest-movies#primary').hasPrimaryFocus, isTrue);
  });

  testWidgets('removing the last row left hands the ring to Nieuwe rij', (tester) async {
    await boot(tester, savedRows: [savedRowJson()], barren: true, catalog: const []);
    await openPanel(tester);

    await activateByLabel(tester, t.unifiedCatalog.homeRows.remove);
    await tester.pumpAndSettle();

    expect(nodeLabelled(tester, 'TvHomeCustomize.newRow').hasPrimaryFocus, isTrue);
  });

  testWidgets('removing an own row takes its stored layout entries with it', (tester) async {
    await boot(tester, savedRows: [savedRowJson()]);
    await layout.setOrder(['#custom:r1', ':pleya:home:latest-movies']);
    await layout.setRowHidden('#custom:r1', true);
    await tester.pumpAndSettle();

    await layout.removeCustomRow('r1');

    expect(layout.customRows, isEmpty);
    expect(layout.order, isNot(contains('#custom:r1')), reason: 'an order entry nothing can reach is invisible state');
    expect(layout.hiddenRowIds, isNot(contains('#custom:r1')));
  });

  // ROW1f. The wizard opened with the ring on Annuleren, one Select from
  // closing itself. `_footer(scale)` is built eagerly into the Column's
  // children while the step body sits in a `LayoutBuilder` that only runs
  // during layout, so `_nodeFor('footer.back')` was the first call and the
  // "first one wins" rule handed it the initial-focus node.
  testWidgets('the wizard opens on the step, not on Annuleren', (tester) async {
    await boot(tester);
    await openPanel(tester);
    await activateByLabel(tester, t.unifiedCatalog.homeRows.newRow);
    await tester.pumpAndSettle();

    // The adopted node keeps the host's own debugLabel, so this asks the tree
    // which control holds the ring rather than asking for a name.
    Focus focusOf(String label) => tester.widget<Focus>(
      find
          .ancestor(
            of: find.descendant(of: find.byKey(tvHomeRowWizardKey), matching: find.text(label)),
            matching: find.byType(Focus),
          )
          .first,
    );

    expect(focusOf(t.unifiedCatalog.moviesTitle).focusNode!.hasPrimaryFocus, isTrue);
    expect(
      focusOf(t.common.cancel).focusNode!.hasPrimaryFocus,
      isFalse,
      reason: 'one Select on Annuleren throws the whole wizard away',
    );
  });

  // A-24b review I2: Instellingen ▸ Home aanpassen ▸ Eigen rij toevoegen on a
  // TV runs this D-pad wizard, not the phone's full-screen page.
  testWidgets('Instellingen "Eigen rij toevoegen" opens the TV wizard on a TV', (tester) async {
    await boot(
      tester,
      body: Builder(builder: (context) => ListView(children: buildHomeLayoutRows(context))),
    );
    await tester.tap(find.text(t.settingsStudio.addOwnRow));
    await tester.pumpAndSettle();
    expect(find.byKey(tvHomeRowWizardKey), findsOneWidget);
  });

  testWidgets('the new-row flow saves a row and Home draws it', (tester) async {
    await boot(tester);
    await openPanel(tester);

    await activateByLabel(tester, t.unifiedCatalog.homeRows.newRow);
    expect(find.byKey(tvHomeRowWizardKey), findsOneWidget);
    expect(find.text(t.unifiedCatalog.homeRows.stepName), findsWidgets);

    await activateByLabel(tester, t.unifiedCatalog.homeRows.next);
    expect(find.text(t.unifiedCatalog.homeRows.sorting), findsOneWidget);

    await activateByLabel(tester, t.unifiedCatalog.homeRows.next);
    await tester.pumpAndSettle();
    // The preview is the row's own question, so the count is the merge's and
    // not a promise: five films in the fixture, every library exhausted.
    // One Text carries count, kind, filters and sort on one line (mockup C3),
    // so this reads the line rather than a widget of its own.
    expect(find.textContaining(t.unifiedCatalog.titleCount(count: 5)), findsOneWidget);

    await activateByLabel(tester, t.unifiedCatalog.homeRows.addRow);
    await tester.pumpAndSettle();

    // Adding closes both the wizard and the panel (DEC-100 (5)), and the row is
    // on Home under the label its filter gives it.
    expect(find.byKey(tvHomeRowWizardKey), findsNothing);
    expect(find.byKey(tvHomeCustomizePanelKey), findsNothing);
    expect(layout.customRows, hasLength(1));
    expect(rowTitles(tester), [
      t.discover.continueWatching,
      t.unifiedCatalog.discovery.allMovies,
      t.discover.recentlyReleased,
      'Recently Added',
    ]);
  });

  Future<void> openPanelFromContextMenu(WidgetTester tester) async {
    final tile = tester
        .widgetList<Focus>(find.byType(Focus))
        .map((f) => f.focusNode)
        .whereType<FocusNode>()
        .firstWhere((n) => n.debugLabel?.startsWith('tvDiscoveryTile_') ?? false);
    tile.requestFocus();
    await tester.pump();
    SelectKeyUpSuppressor.clearSuppression();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.select);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();

    // By key, not by label: the footer behind the menu carries the same words,
    // which is the point of A1a and A1b being one entry in two places.
    final extra = find.byKey(const ValueKey('tvContextMenuExtraAction'));
    expect(extra, findsOneWidget);
    expect(find.descendant(of: extra, matching: find.text(t.unifiedCatalog.homeRows.customize)), findsOneWidget);

    // From the label inside the row, not from the row: `Focus.maybeOf` walks
    // up, and the row's own focus node lives below it.
    final focus = Focus.maybeOf(
      tester.element(find.descendant(of: extra, matching: find.text(t.unifiedCatalog.homeRows.customize))),
      scopeOk: true,
    )!;
    focus.requestFocus();
    await tester.pump();
    SelectKeyUpSuppressor.clearSuppression();
    await press(tester, LogicalKeyboardKey.select);
    // Twice: the menu's own close animation has to finish before the entry's
    // callback runs, which is deliberate — see `showTvUnifiedContextMenu`.
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();

    expect(find.byKey(tvHomeCustomizePanelKey), findsOneWidget);
  }

  testWidgets('the context menu on a Home card carries the same entry', (tester) async {
    await boot(tester, savedRows: [savedRowJson()]);

    await openPanelFromContextMenu(tester);
  });
  testWidgets('AUDIT column alignment between own and backend rows', (tester) async {
    await boot(tester, savedRows: [savedRowJson()]);
    await openPanel(tester);
    Rect bounds(String label) =>
        tester.getRect(find.byWidgetPredicate((w) => w is Focus && w.focusNode == nodeLabelled(tester, label)).first);
    final own = bounds('TvHomeCustomize.#custom:r1#down');
    final backend = bounds('TvHomeCustomize.:pleya:home:latest-movies#down');
    print('AUDIT down-column x: own=${own.center.dx}, backend=${backend.center.dx}');
    expect(
      own.center.dx,
      closeTo(backend.center.dx, 1),
      reason: 'the same action column must stay visually aligned across rows',
    );
  });

  testWidgets('AUDIT new-row save focuses its first card', (tester) async {
    await boot(tester);
    await openPanel(tester);
    await activateByLabel(tester, t.unifiedCatalog.homeRows.newRow);
    await activateByLabel(tester, t.unifiedCatalog.homeRows.next);
    await activateByLabel(tester, t.unifiedCatalog.homeRows.next);
    await activateByLabel(tester, t.unifiedCatalog.homeRows.addRow);
    await tester.pumpAndSettle();
    final ownRow = tester
        .widgetList<TvContentRow>(find.byType(TvContentRow))
        .firstWhere((r) => r.hub.title == t.unifiedCatalog.discovery.allMovies);
    final expected = 'tvDiscoveryTile_${ownRow.hub.groups.first.groupId}';
    print('AUDIT after-save focus=${FocusManager.instance.primaryFocus?.debugLabel}; expected=$expected');
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      expected,
      reason: 'DEC-100(5) returns to the first card of the new row',
    );
  });

  testWidgets('AUDIT preview refresh does not permit saving the old answer', (tester) async {
    await boot(tester);
    final groups = tester
        .widgetList<TvContentRow>(find.byType(TvContentRow))
        .firstWhere((r) => r.hub.title == t.discover.recentlyReleased)
        .hub
        .groups;
    var requests = 0;
    HomeCustomRow? saved;
    final pending = Completer<HomeCustomRowContent>();
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          theme: monoTheme(dark: true),
          home: Scaffold(
            body: TvHomeRowWizard(
              librariesFor: (_) => const [],
              preview: (_) =>
                  ++requests == 1 ? Future.value(HomeCustomRowContent(groups: groups, isExact: true)) : pending.future,
              onSave: (row) => saved = row,
              onCancel: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await activateByLabel(tester, t.unifiedCatalog.homeRows.next);
    await activateByLabel(tester, t.unifiedCatalog.homeRows.next);
    expect(find.text(t.unifiedCatalog.homeRows.addRow), findsOneWidget);
    final previousSave = tester
        .widget<TvPanelButton>(find.widgetWithText(TvPanelButton, t.unifiedCatalog.homeRows.addRow))
        .onPressed;
    await activateByLabel(tester, t.unifiedCatalog.homeRows.back);
    await activateByLabel(tester, t.unifiedCatalog.homeRows.back);
    await activateByLabel(tester, t.unifiedCatalog.seriesTitle);
    await activateByLabel(tester, t.unifiedCatalog.homeRows.next);
    final next = tester.widget<TvPanelButton>(find.widgetWithText(TvPanelButton, t.unifiedCatalog.homeRows.next));
    next.onPressed();
    await tester.pump();
    print(
      'AUDIT pending preview requests=$requests; save buttons=${find.text(t.unifiedCatalog.homeRows.addRow).evaluate().length}',
    );
    previousSave();
    expect(saved, isNull, reason: 'a previously built save callback must also reject stale content');
    expect(
      find.text(t.unifiedCatalog.homeRows.addRow),
      findsNothing,
      reason: 'a pending preview must not reuse the previous nonempty result as save permission',
    );
    pending.complete(HomeCustomRowContent.empty);
    await tester.pumpAndSettle();
  });

  testWidgets('AUDIT remove-column round trip follows the explicit clamp contract', (tester) async {
    await boot(tester, savedRows: [savedRowJson()]);
    await openPanel(tester);
    final remove = nodeLabelled(tester, 'TvHomeCustomize.#custom:r1#remove');
    remove.requestFocus();
    await tester.pumpAndSettle();
    await press(tester, LogicalKeyboardKey.arrowDown);
    await press(tester, LogicalKeyboardKey.arrowUp);
    print('AUDIT down-up focus=${FocusManager.instance.primaryFocus?.debugLabel}');
    expect(
      nodeLabelled(tester, 'TvHomeCustomize.#custom:r1#primary').hasPrimaryFocus,
      isTrue,
      reason: 'current explicit contract clamps to the shorter row column',
    );
  });

  for (final language in [AppLocale.en, AppLocale.nl]) {
    testWidgets('AUDIT ${language.name} mixed rows keep horizontal navigation on their own row', (tester) async {
      await boot(
        tester,
        savedRows: [
          savedRowJson(),
          savedRowJson(id: 'r2', name: 'Een tweede eigen rij'),
        ],
      );
      await tester.runAsync(() => LocaleSettings.setLocale(language));
      await tester.pumpAndSettle();
      await openPanel(tester);
      final down = nodeLabelled(tester, 'TvHomeCustomize.#custom:r2#down');
      down.requestFocus();
      await tester.pumpAndSettle();
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(nodeLabelled(tester, 'TvHomeCustomize.#custom:r2#primary').hasPrimaryFocus, isTrue);
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(nodeLabelled(tester, 'TvHomeCustomize.#custom:r2#remove').hasPrimaryFocus, isTrue);
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(nodeLabelled(tester, 'TvHomeCustomize.#custom:r2#remove').hasPrimaryFocus, isTrue);
      await press(tester, LogicalKeyboardKey.arrowLeft);
      expect(nodeLabelled(tester, 'TvHomeCustomize.#custom:r2#primary').hasPrimaryFocus, isTrue);
      await press(tester, LogicalKeyboardKey.arrowLeft);
      expect(down.hasPrimaryFocus, isTrue);
    });
  }

  testWidgets('AUDIT many rows scroll the last control into view', (tester) async {
    await boot(
      tester,
      savedRows: [
        for (var i = 0; i < 12; i++) savedRowJson(id: 'r$i', name: 'Een lange rijnaam nummer $i met Science Fiction'),
      ],
    );
    await openPanel(tester);
    nodeLabelled(tester, 'TvHomeCustomize.#custom:r0#primary').requestFocus();
    await tester.pumpAndSettle();
    for (var i = 0; i < 13; i++) {
      await press(tester, LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
    }
    final focus = FocusManager.instance.primaryFocus!;
    final rect = tester.getRect(find.byWidgetPredicate((w) => w is Focus && w.focusNode == focus).first);
    print('AUDIT last row focus=${focus.debugLabel}; rect=$rect');
    expect(rect.top, greaterThanOrEqualTo(0));
    expect(rect.bottom, lessThanOrEqualTo(tester.view.physicalSize.height));
    expect(tester.takeException(), isNull);
  });

  testWidgets('AUDIT hiding then showing restores the Home row', (tester) async {
    await boot(tester, savedRows: [savedRowJson()]);
    await openPanel(tester);
    final hide = nodeLabelled(tester, 'TvHomeCustomize.:pleya:home:latest-movies#primary');
    hide.requestFocus();
    await tester.pumpAndSettle();
    SelectKeyUpSuppressor.clearSuppression();
    await press(tester, LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
    expect(layout.hiddenRowIds, contains(':pleya:home:latest-movies'));
    expect(hide.hasPrimaryFocus, isTrue);
    SelectKeyUpSuppressor.clearSuppression();
    await press(tester, LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
    expect(layout.hiddenRowIds, isNot(contains(':pleya:home:latest-movies')));
    await activateByLabel(tester, t.unifiedCatalog.homeRows.done);
    expect(rowTitles(tester), contains(t.discover.recentlyReleased));
  });

  testWidgets('AUDIT moving repeatedly retains the row and the down button focus', (tester) async {
    await boot(
      tester,
      savedRows: [
        savedRowJson(),
        savedRowJson(id: 'r2', name: 'Tweede rij'),
      ],
    );
    await openPanel(tester);
    final down = nodeLabelled(tester, 'TvHomeCustomize.#custom:r1#down');
    down.requestFocus();
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      SelectKeyUpSuppressor.clearSuppression();
      await press(tester, LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
      expect(down.hasPrimaryFocus, isTrue);
    }
    expect(layout.order.last, '#custom:r1');
  });

  testWidgets('AUDIT cancel new row returns to the existing panel without a write', (tester) async {
    await boot(tester, savedRows: [savedRowJson()]);
    await openPanel(tester);
    await activateByLabel(tester, t.unifiedCatalog.homeRows.newRow);
    await activateByLabel(tester, t.common.cancel);
    expect(find.byKey(tvHomeCustomizePanelKey), findsOneWidget);
    expect(find.byKey(tvHomeRowWizardKey), findsNothing);
    expect(layout.customRows, hasLength(1));
  });

  testWidgets('AUDIT saving an edit keeps its row id and returns to the panel', (tester) async {
    await boot(tester, savedRows: [savedRowJson()]);
    await openPanel(tester);
    await activateByLabel(tester, t.unifiedCatalog.homeRows.edit);
    await activateByLabel(tester, t.unifiedCatalog.homeRows.next);
    await activateByLabel(tester, t.unifiedCatalog.homeRows.next);
    await activateByLabel(tester, t.unifiedCatalog.homeRows.saveRow);
    expect(find.byKey(tvHomeCustomizePanelKey), findsOneWidget);
    expect(layout.customRows.single.id, 'r1');
    expect(nodeLabelled(tester, 'TvHomeCustomize.#custom:r1#primary').hasPrimaryFocus, isTrue);
  });

  testWidgets('AUDIT an initially empty preview cannot be saved', (tester) async {
    await boot(tester, catalog: const []);
    await openPanel(tester);
    await activateByLabel(tester, t.unifiedCatalog.homeRows.newRow);
    await activateByLabel(tester, t.unifiedCatalog.homeRows.next);
    await activateByLabel(tester, t.unifiedCatalog.homeRows.next);
    expect(find.text(t.unifiedCatalog.homeRows.addRow), findsNothing);
    expect(find.text(t.unifiedCatalog.homeRows.adjustFilters), findsOneWidget);
    expect(layout.customRows, isEmpty);
  });

  Future<void> activateDuringLoad(WidgetTester tester, String label) async {
    final focus = Focus.maybeOf(tester.element(find.text(label).first), scopeOk: true)!;
    focus.requestFocus();
    await tester.pump();
    SelectKeyUpSuppressor.clearSuppression();
    await press(tester, LogicalKeyboardKey.select);
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<HomeCustomRowContent> controlledWizard(
    WidgetTester tester, {
    required Future<HomeCustomRowContent> Function(HomeCustomRow) preview,
    required ValueChanged<HomeCustomRow> save,
  }) async {
    await boot(tester);
    final groups = tester
        .widgetList<TvContentRow>(find.byType(TvContentRow))
        .firstWhere((r) => r.hub.title == t.discover.recentlyReleased)
        .hub
        .groups;
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          theme: monoTheme(dark: true),
          home: Scaffold(
            body: TvHomeRowWizard(librariesFor: (_) => const [], preview: preview, onSave: save, onCancel: () {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return HomeCustomRowContent(groups: groups, isExact: true);
  }

  Future<void> startPreview(WidgetTester tester) async {
    await activateDuringLoad(tester, t.unifiedCatalog.homeRows.next);
    await activateDuringLoad(tester, t.unifiedCatalog.homeRows.next);
  }

  Future<void> switchKindDuringPreview(WidgetTester tester, MediaKind kind) async {
    await activateDuringLoad(tester, t.unifiedCatalog.homeRows.back);
    await activateDuringLoad(tester, t.unifiedCatalog.homeRows.back);
    await activateDuringLoad(
      tester,
      kind == MediaKind.movie ? t.unifiedCatalog.moviesTitle : t.unifiedCatalog.seriesTitle,
    );
    await startPreview(tester);
  }

  testWidgets('PREVIEW1 rapid kind changes reject reversed responses and stale save callbacks', (tester) async {
    final answers = <Completer<HomeCustomRowContent>>[];
    final kinds = <MediaKind>[];
    final saved = <HomeCustomRow>[];
    final nonempty = await controlledWizard(
      tester,
      preview: (row) {
        kinds.add(row.kind);
        final answer = Completer<HomeCustomRowContent>();
        answers.add(answer);
        return answer.future;
      },
      save: saved.add,
    );
    await startPreview(tester);
    await switchKindDuringPreview(tester, MediaKind.show);
    await switchKindDuringPreview(tester, MediaKind.movie);
    expect(kinds, [MediaKind.movie, MediaKind.show, MediaKind.movie]);
    answers[2].complete(nonempty);
    await tester.pumpAndSettle();
    final save = tester
        .widget<TvPanelButton>(find.widgetWithText(TvPanelButton, t.unifiedCatalog.homeRows.addRow))
        .onPressed;
    answers[1].complete(HomeCustomRowContent.empty);
    answers[0].completeError(StateError('old failed request'));
    await tester.pumpAndSettle();
    expect(find.text(t.common.error), findsNothing);
    expect(find.text(t.unifiedCatalog.homeRows.addRow), findsOneWidget);
    save();
    expect(saved.single.kind, MediaKind.movie);
    save();
    expect(saved, hasLength(1), reason: 'the completed save is consumed once');
  });

  for (final fails in [false, true]) {
    testWidgets('PREVIEW1 ${fails ? "failed" : "empty"} answer cannot save and can be retried', (tester) async {
      var pending = Completer<HomeCustomRowContent>();
      final saved = <HomeCustomRow>[];
      final nonempty = await controlledWizard(tester, preview: (_) => pending.future, save: saved.add);
      await startPreview(tester);
      expect(find.text(t.unifiedCatalog.homeRows.addRow), findsNothing);
      if (fails) {
        pending.completeError(StateError('controlled preview failure'));
      } else {
        pending.complete(HomeCustomRowContent.empty);
      }
      await tester.pumpAndSettle();
      expect(find.text(t.unifiedCatalog.homeRows.addRow), findsNothing);
      if (fails) expect(find.text(t.common.error), findsOneWidget);
      pending = Completer<HomeCustomRowContent>();
      await activateDuringLoad(tester, t.unifiedCatalog.homeRows.adjustFilters);
      await activateDuringLoad(tester, t.unifiedCatalog.homeRows.next);
      pending.complete(nonempty);
      await tester.pumpAndSettle();
      await activateByLabel(tester, t.unifiedCatalog.homeRows.addRow);
      expect(saved, hasLength(1));
    });
  }

  testWidgets('PREVIEW1 back during loading invalidates the late answer', (tester) async {
    final pending = Completer<HomeCustomRowContent>();
    final nonempty = await controlledWizard(tester, preview: (_) => pending.future, save: (_) => fail('must not save'));
    await startPreview(tester);
    await activateDuringLoad(tester, t.unifiedCatalog.homeRows.back);
    pending.complete(nonempty);
    await tester.pumpAndSettle();
    expect(find.text(t.unifiedCatalog.homeRows.sorting), findsOneWidget);
    expect(find.text(t.unifiedCatalog.homeRows.addRow), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final locale in [AppLocale.en, AppLocale.nl]) {
    testWidgets('COLS1 ${locale.name} all action columns align at 1038x584 without a fake remove stop', (tester) async {
      await boot(tester, savedRows: [savedRowJson()]);
      await tester.runAsync(() => LocaleSettings.setLocale(locale));
      await tester.pumpAndSettle();
      await openPanel(tester);
      final tiles = tester.widgetList<TvHomeEntryRowTile>(find.byType(TvHomeEntryRowTile));
      final own = tiles.firstWhere((t) => t.entry.isCustom);
      final backend = tiles.firstWhere((t) => !t.entry.isCustom);
      Rect bounds(FocusNode node) =>
          tester.getRect(find.byWidgetPredicate((w) => w is Focus && w.focusNode == node).first);
      for (final pair in [
        (own.upNode, backend.upNode),
        (own.downNode, backend.downNode),
        (own.primaryNode, backend.primaryNode),
      ]) {
        expect(bounds(pair.$1).center.dx, closeTo(bounds(pair.$2).center.dx, 0.01));
      }
      for (final label in [
        t.unifiedCatalog.homeRows.hide,
        t.unifiedCatalog.homeRows.edit,
        t.unifiedCatalog.homeRows.remove,
      ]) {
        expect(
          tester.renderObject<RenderParagraph>(find.text(label).first).didExceedMaxLines,
          isFalse,
          reason: 'action labels must remain readable within their shared columns',
        );
      }
      expect(backend.removeNode, isNull);
      expect(backend.onRemove, isNull);
      expect(tester.takeException(), isNull);
    });
  }

  for (final outcome in ['loaded', 'removed', 'empty', 'failed', 'hidden']) {
    testWidgets('FOCUS1 delayed new row $outcome resolves focus safely', (tester) async {
      await boot(tester);
      await openPanel(tester);
      await activateByLabel(tester, t.unifiedCatalog.homeRows.newRow);
      await activateByLabel(tester, t.unifiedCatalog.homeRows.next);
      await activateByLabel(tester, t.unifiedCatalog.homeRows.next);
      final gate = Completer<void>();
      client.loadGate = gate;
      if (outcome == 'empty') client.catalog.clear();
      if (outcome == 'failed') client.failLoad = true;
      await activateByLabel(tester, t.unifiedCatalog.homeRows.addRow);
      expect(find.byKey(tvHomeCustomizePanelKey), findsNothing);
      expect(nodeLabelled(tester, 'tvHomeCustomizeFooter').hasPrimaryFocus, isTrue);
      final id = layout.customRows.single.id;
      if (outcome == 'removed') await layout.removeCustomRow(id);
      if (outcome == 'hidden') await layout.setRowHidden('#custom:$id', true);
      gate.complete();
      await tester.pumpAndSettle();
      if (outcome == 'loaded') {
        final own = tester
            .widgetList<TvContentRow>(find.byType(TvContentRow))
            .firstWhere((r) => r.hub.title == t.unifiedCatalog.discovery.allMovies);
        expect(FocusManager.instance.primaryFocus?.debugLabel, 'tvDiscoveryTile_${own.hub.groups.first.groupId}');
      } else {
        expect(nodeLabelled(tester, 'tvHomeCustomizeFooter').hasPrimaryFocus, isTrue);
        await press(tester, LogicalKeyboardKey.arrowUp);
        await tester.pumpAndSettle();
        expect(
          nodeLabelled(tester, 'tvHomeCustomizeFooter').hasPrimaryFocus,
          isFalse,
          reason: 'fallback remains navigable',
        );
      }
      expect(tester.takeException(), isNull);
    });
  }

  for (final reopenPanel in [true, false]) {
    testWidgets('FOCUS1 late load respects ${reopenPanel ? "a reopened panel" : "subsequent user navigation"}', (
      tester,
    ) async {
      await boot(tester);
      await openPanel(tester);
      await activateByLabel(tester, t.unifiedCatalog.homeRows.newRow);
      await activateByLabel(tester, t.unifiedCatalog.homeRows.next);
      await activateByLabel(tester, t.unifiedCatalog.homeRows.next);
      final gate = Completer<void>();
      client.loadGate = gate;
      await activateByLabel(tester, t.unifiedCatalog.homeRows.addRow);
      if (reopenPanel) {
        await openPanel(tester);
      } else {
        await press(tester, LogicalKeyboardKey.arrowUp);
        await tester.pumpAndSettle();
      }
      final focus = FocusManager.instance.primaryFocus;
      gate.complete();
      await tester.pumpAndSettle();
      expect(
        FocusManager.instance.primaryFocus,
        same(focus),
        reason: 'a late row must not steal focus from the current interaction',
      );
    });
  }

  for (final action in ['add', 'cancel', 'edit']) {
    testWidgets('HOST1 production overlay preserves the Home $action flow', (tester) async {
      await boot(tester, overlayHost: true, savedRows: action == 'edit' ? [savedRowJson()] : const []);
      await openPanel(tester);
      await activateByLabel(
        tester,
        action == 'edit' ? t.unifiedCatalog.homeRows.edit : t.unifiedCatalog.homeRows.newRow,
      );
      if (action == 'cancel') {
        await activateByLabel(tester, t.common.cancel);
        expect(find.byKey(tvHomeCustomizePanelKey), findsOneWidget);
        expect(layout.customRows, isEmpty);
      } else {
        await activateByLabel(tester, t.unifiedCatalog.homeRows.next);
        await activateByLabel(tester, t.unifiedCatalog.homeRows.next);
        await activateByLabel(
          tester,
          action == 'edit' ? t.unifiedCatalog.homeRows.saveRow : t.unifiedCatalog.homeRows.addRow,
        );
        expect(layout.customRows, hasLength(1));
        if (action == 'edit') {
          expect(find.byKey(tvHomeCustomizePanelKey), findsOneWidget);
        } else {
          final own = tester
              .widgetList<TvContentRow>(find.byType(TvContentRow))
              .firstWhere((r) => r.hub.title == t.unifiedCatalog.discovery.allMovies);
          expect(FocusManager.instance.primaryFocus?.debugLabel, 'tvDiscoveryTile_${own.hub.groups.first.groupId}');
        }
      }
    });
  }

  testWidgets('HOST1 filter and sort drilldowns return to the same live wizard', (tester) async {
    await boot(tester, overlayHost: true);
    await openPanel(tester);
    await activateByLabel(tester, t.unifiedCatalog.homeRows.newRow);
    await activateByLabel(tester, t.unifiedCatalog.homeRows.next);
    final wizard = tester.state(find.byKey(tvHomeRowWizardKey));
    await activateByLabel(tester, t.unifiedCatalog.homeRows.status);
    final filters = tester.widget<TvCatalogSidePanel>(find.byType(TvCatalogSidePanel));
    expect(filters.entry, TvCatalogSidePanelEntry.filters);
    filters.onApplyFilters(filters.selection);
    await tester.pumpAndSettle();
    expect(tester.state(find.byKey(tvHomeRowWizardKey)), same(wizard));
    expect(nodeLabelled(tester, 'TvHomeRowWizard.filter.status').hasPrimaryFocus, isTrue);
    await activateByLabel(tester, t.unifiedCatalog.homeRows.sorting);
    final sortPage = tester.widget<TvCatalogSidePanel>(find.byType(TvCatalogSidePanel));
    expect(sortPage.entry, TvCatalogSidePanelEntry.sort);
    sortPage.onChooseSort(UnifiedCatalogSort.titleDesc);
    await tester.pumpAndSettle();
    expect(tester.state(find.byKey(tvHomeRowWizardKey)), same(wizard));
    expect(nodeLabelled(tester, 'TvHomeRowWizard.filter.sort').hasPrimaryFocus, isTrue);
    await activateByLabel(tester, t.unifiedCatalog.homeRows.next);
    await activateByLabel(tester, t.unifiedCatalog.homeRows.addRow);
    expect(layout.customRows.single.sort, UnifiedCatalogSort.titleDesc);
    expect(find.byKey(tvHomeCustomizePanelKey), findsNothing);
  });
  // F1 (22 December 2026): the wizard's sort step lists fields, as every other
  // sort list does, and only the fields the row loader can run without asking
  // a server what it offers.
  testWidgets('the sort step lists the five fields of a row, and the same row again turns the direction', (
    tester,
  ) async {
    await boot(tester, overlayHost: true);
    await openPanel(tester);
    await activateByLabel(tester, t.unifiedCatalog.homeRows.newRow);
    await activateByLabel(tester, t.unifiedCatalog.homeRows.next);
    await activateByLabel(tester, t.unifiedCatalog.homeRows.sorting);

    final panel = find.byType(TvCatalogSidePanel);
    final named = {for (final sort in UnifiedCatalogSort.named) sort.field};
    for (final field in tvCatalogSortFields) {
      final offered = find.descendant(of: panel, matching: find.text(tvCatalogSortFieldLabel(field)));
      if (!named.contains(field)) expect(offered, findsNothing, reason: '${field.name} is not a field a row can run');
    }
    final title = tvCatalogSortFieldLabel(UnifiedCatalogSortField.title);
    expect(find.descendant(of: panel, matching: find.text(title)), findsOneWidget);
    expect(
      find.descendant(of: panel, matching: find.byType(TvCatalogRailSheetRow)).evaluate().length,
      lessThanOrEqualTo(5),
    );

    // The row in force is Title A-Z; choosing it again turns it over.
    await activateByLabel(tester, title);
    await activateByLabel(tester, t.unifiedCatalog.homeRows.next);
    await activateByLabel(tester, t.unifiedCatalog.homeRows.addRow);
    expect(layout.customRows.single.sort, UnifiedCatalogSort.titleDesc);
  });

  testWidgets('HOST1 context-menu creation focuses the new first card', (tester) async {
    await boot(tester, overlayHost: true);

    await openPanelFromContextMenu(tester);
    await activateByLabel(tester, t.unifiedCatalog.homeRows.newRow);
    await activateByLabel(tester, t.unifiedCatalog.homeRows.next);
    await activateByLabel(tester, t.unifiedCatalog.homeRows.next);
    await activateByLabel(tester, t.unifiedCatalog.homeRows.addRow);
    final own = tester
        .widgetList<TvContentRow>(find.byType(TvContentRow))
        .firstWhere((r) => r.hub.title == t.unifiedCatalog.discovery.allMovies);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'tvDiscoveryTile_${own.hub.groups.first.groupId}');
  });
}
