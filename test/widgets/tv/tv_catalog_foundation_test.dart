import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:pleya/services/unified_catalog/unified_catalog_query.dart';
import 'package:pleya/widgets/tv/tv_catalog_sort_fields.dart';
import 'package:pleya/focus/dpad_navigator.dart';
import 'package:pleya/focus/input_mode_tracker.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/library_filter_result.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_filter.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/media/server_capabilities.dart';
import 'package:pleya/services/unified_catalog/source_cursor.dart';
import 'package:pleya/services/unified_catalog/unified_catalog_filters.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/widgets/overlay_sheet.dart';
import 'package:pleya/widgets/overlay_sheet_geometry.dart';
import 'package:pleya/widgets/tv/tv_catalog_filter_panel.dart';
import 'package:pleya/widgets/tv/tv_catalog_sort_panel.dart';

/// Fase 5A: the shared TV panel, focus and geometry foundation the Films and
/// Series surfaces sit on (docs/tvos-unified-experience.md hoofdstuk 8, 10.6,
/// 14.1 and 14.4).
///
/// The geometry *numbers* are already locked by
/// `test/widgets/overlay_sheet_geometry_test.dart`, which fase 4 wrote. What
/// was never asserted anywhere is the panel's cast shadow — the one piece of
/// the TV panel contract that says it floats rather than being a hole cut in
/// the page — and the focus lifecycle fase 5A generalised out of the source
/// picker. Both are here.

Widget _shell(WidgetBuilder body) => TranslationProvider(
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: monoTheme(dark: true),
    home: InputModeTracker(
      child: OverlaySheetHost(child: Builder(builder: body)),
    ),
  ),
);

/// [alignment] stays null unless a case is specifically about a caller that
/// places itself: null is what every surface in the app passes, and on a
/// television the two mean different things (OVR2).
OverlaySheetGeometry _resolve({
  required OverlaySheetPresentation presentation,
  required bool isTV,
  Size size = const Size(1038, 584),
  Alignment? alignment,
}) => resolveOverlaySheetGeometry(presentation: presentation, viewport: size, alignment: alignment, isTV: isTV);

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(key);
  await tester.sendKeyUpEvent(key);
  await tester.pumpAndSettle();
}

/// Focuses the control showing [label] and presses Select on it.
///
/// `FocusableWrapper` is a D-pad widget and carries no tap handler at all, so a
/// `tester.tap` on one of these silently does nothing — which is also the
/// honest way to drive a 10-foot surface in a test. Same helper the fase-4
/// picker tests use, for the same reason.
Future<void> _activateByLabel(WidgetTester tester, String label, {int index = 0}) async {
  final finder = find.text(label);
  final focus = Focus.maybeOf(tester.element(index == 0 ? finder.first : finder.at(index)), scopeOk: true)!;
  focus.requestFocus();
  await tester.pumpAndSettle();
  expect(focus.hasPrimaryFocus, isTrue, reason: 'the control under test must actually hold the focus');
  SelectKeyUpSuppressor.clearSuppression();
  await _press(tester, LogicalKeyboardKey.select);
}

/// A client that answers exactly one question: which filter values a library
/// has. That is the only method `loadUnifiedFilterOptions` calls on a non-Plex
/// client, so this is the whole seam and not a stand-in for a backend.
///
/// [values] null means "never answers", which is how the loading state is
/// reached without a timer or a real network.
class _FilterValuesClient implements MediaServerClient {
  _FilterValuesClient({
    required this.genres,
    this.audioLanguages = const [],
    this.contentRatings = const [],
    this.release,
  });

  /// Null hangs forever; a list resolves immediately.
  final List<String>? genres;
  final List<String> audioLanguages;
  final List<String> contentRatings;

  /// When set, the answer waits for it.
  final Completer<void>? release;

  @override
  Future<LibraryFilterResult> fetchLibraryFiltersWithValues(String libraryId) async {
    final answer = genres;
    if (answer == null) return Completer<LibraryFilterResult>().future;
    await release?.future;
    return Future.value(
      LibraryFilterResult(
        filters: const [],
        cachedValues: {
          'genre': [for (final genre in answer) MediaFilterValue(key: genre, title: genre)],
          'audioLanguage': [for (final code in audioLanguages) MediaFilterValue(key: code, title: code)],
          'contentRating': [for (final rating in contentRatings) MediaFilterValue(key: rating, title: rating)],
        },
      ),
    );
  }

  @override
  MediaBackend get backend => MediaBackend.jellyfin;

  @override
  ServerCapabilities get capabilities => ServerCapabilities.jellyfin;

  @override
  ServerId get serverId => ServerId('nas');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  // `SelectKeyUpSuppressor` is process-global: a test that activates something
  // leaves it armed, and the next test's first Select press would be eaten.
  setUp(SelectKeyUpSuppressor.clearSuppression);

  // These are 10-foot surfaces, and the overlay host only autofocuses on TV or
  // in keyboard mode (`_autoFocus`) — without the override the panel opens with
  // nothing focused and every focus assertion below would pass or fail for the
  // wrong reason.
  setUpAll(() => TvDetectionService.debugSetAppleTVOverride(true));
  tearDownAll(() => TvDetectionService.debugSetAppleTVOverride(null));

  group('panel shadow is TV-panel-only', () {
    // Hoofdstuk 14.1's centred 10-foot modal has to read as standing in front
    // of a wall of posters. `monoTheme` sets `ColorScheme.shadow` to
    // transparent on purpose — Material elevation paints nothing in this app —
    // so a surface that should cast one says so explicitly through the
    // geometry, and nothing else in the app may inherit it.
    test('TV + panel casts a two-layer shadow', () {
      final shadows = _resolve(presentation: OverlaySheetPresentation.panel, isTV: true).shadows;
      expect(shadows, hasLength(2), reason: 'an ambient layer to separate, a contact layer to seat it');
      expect(shadows.every((s) => s.blurRadius > 0), isTrue);
      expect(shadows.every((s) => s.offset.dy > 0), isTrue, reason: 'lit from above, like the panel surface itself');
      expect(
        shadows.first.blurRadius,
        greaterThan(shadows.last.blurRadius),
        reason: 'the ambient layer is the wide one; a tight-only shadow reads as a border',
      );
    });

    // Since OVR1b there is no second TV geometry to keep clean: a sheet on TV
    // *is* the panel, shadow and all. What still has to hold is that the
    // shadow belongs to the television and to nothing else, which the two
    // off-TV cases below pin.
    test('TV + sheet resolves to the same casting panel', () {
      final sheet = _resolve(presentation: OverlaySheetPresentation.sheet, isTV: true);
      final panel = _resolve(presentation: OverlaySheetPresentation.panel, isTV: true);
      expect(sheet, panel);
      expect(sheet.shadows, hasLength(2));
      expect(sheet.alignment, Alignment.center);
    });

    // OVR2. A surface that places itself is still lifted off the page, so it
    // keeps the shadow; what it does not keep is the panel's centring.
    test('TV + a sheet that placed itself keeps the shadow and loses the centring', () {
      final placed = _resolve(presentation: OverlaySheetPresentation.sheet, isTV: true, alignment: Alignment.topCenter);

      expect(placed.shadows, hasLength(2));
      expect(placed.alignment, Alignment.topCenter);
      expect(placed.verticalEdgePadding, greaterThan(0), reason: 'an edge on a TV is the overscan band');
    });

    // The iOS/macOS regression lock. `panel` off TV is the desktop/phone path
    // fase 4 did not touch and fase 5 must not either.
    for (final size in const [Size(390, 844), Size(1440, 900)]) {
      test('${size.width.toInt()}x${size.height.toInt()} off TV casts nothing', () {
        final panel = _resolve(presentation: OverlaySheetPresentation.panel, isTV: false, size: size);
        expect(panel.shadows, isEmpty);
      });
    }

    test('off TV a panel keeps its 560-wide centred box, unchanged by the TV branch', () {
      final panel = _resolve(presentation: OverlaySheetPresentation.panel, isTV: false, size: const Size(1440, 900));
      expect(panel.constraints.maxWidth, 560);
      expect(panel.alignment, Alignment.center);
      expect(panel.allowPointerAnchor, isFalse);
    });
  });

  group('launcher focus restore is one shared mechanism', () {
    late FocusNode launcher;

    setUp(() => launcher = FocusNode(debugLabel: 'launcher'));
    tearDown(() => launcher.dispose());

    /// The launcher is the control's *own* focus node, which is the shape
    /// production has: a header action or a card is what holds focus when it
    /// opens a panel. Wrapping the button in a separate `Focus` instead would
    /// test a node the app never restores to.
    Future<void> pumpLauncher(WidgetTester tester, {required Future<void> Function(BuildContext) open}) async {
      await tester.pumpWidget(
        _shell(
          (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                autofocus: true,
                focusNode: launcher,
                onPressed: () => open(context),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(launcher.hasPrimaryFocus, isTrue);
    }

    testWidgets('closing the sort panel hands focus back to the launcher', (tester) async {
      await pumpLauncher(
        tester,
        open: (context) => showTvCatalogSortPanel(
          context,
          selected: UnifiedCatalogSort.titleAsc,
          capabilities: unifiedFilterCapabilitiesFor(const [MediaBackend.plex]),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(launcher.hasPrimaryFocus, isFalse, reason: 'the panel took focus');

      await _activateByLabel(tester, t.common.close);
      expect(
        launcher.hasPrimaryFocus,
        isTrue,
        reason: 'hoofdstuk 14.4: closing restores the exact control that opened it',
      );
    });

    testWidgets('choosing an option also restores the launcher', (tester) async {
      UnifiedCatalogSort? chosen;
      await pumpLauncher(
        tester,
        open: (context) async => chosen = await showTvCatalogSortPanel(
          context,
          selected: UnifiedCatalogSort.titleAsc,
          capabilities: unifiedFilterCapabilitiesFor(const [MediaBackend.plex]),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      // One row per field since F1 (22 December 2026); a field starts in its
      // own direction.
      await _activateByLabel(tester, tvCatalogSortFieldLabel(UnifiedCatalogSortField.addedAt));

      expect(chosen, UnifiedCatalogSort.recentlyAdded);
      expect(launcher.hasPrimaryFocus, isTrue);
    });

    // A picker or panel that ended in a route replacement has no control left
    // to go back to. The restore must notice, not throw.
    testWidgets('a launcher that left the tree is skipped rather than crashing', (tester) async {
      var showLauncher = true;
      late StateSetter setOuterState;

      await tester.pumpWidget(
        _shell(
          (context) => StatefulBuilder(
            builder: (context, setState) {
              setOuterState = setState;
              return Scaffold(
                body: Center(
                  child: showLauncher
                      ? ElevatedButton(
                          autofocus: true,
                          focusNode: launcher,
                          onPressed: () => showTvCatalogSortPanel(
                            context,
                            selected: UnifiedCatalogSort.titleAsc,
                            capabilities: unifiedFilterCapabilitiesFor(const [MediaBackend.plex]),
                          ),
                          child: const Text('open'),
                        )
                      : const Text('gone'),
                ),
              );
            },
          ),
        ),
      );

      await tester.pumpAndSettle();
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      setOuterState(() => showLauncher = false);
      await tester.pump();
      await _activateByLabel(tester, t.common.close);

      expect(tester.takeException(), isNull);
      expect(find.text('gone'), findsOneWidget);
    });
  });

  group('filter panel batches behind Apply', () {
    final libraries = <CatalogLibrary>[
      (
        serverId: ServerId('nas'),
        serverName: 'NAS',
        libraryId: '1',
        libraryTitle: 'Films 4K',
        backend: MediaBackend.plex,
      ),
      (
        serverId: ServerId('attic'),
        serverName: 'Zolder',
        libraryId: '2',
        libraryTitle: 'Movies',
        backend: MediaBackend.jellyfin,
      ),
    ];

    Future<UnifiedCatalogFilterSelection?> openPanel(
      WidgetTester tester, {
      UnifiedCatalogFilterSelection selection = UnifiedCatalogFilterSelection.empty,
      List<CatalogLibrary>? withLibraries,
      TvCatalogFilterSection section = TvCatalogFilterSection.status,
      MediaServerClient? client,
    }) async {
      UnifiedCatalogFilterSelection? result;
      var completed = false;
      await tester.pumpWidget(
        _shell(
          (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  result = await showTvCatalogFilterPanel(
                    context,
                    selection: selection,
                    capabilities: unifiedFilterCapabilitiesFor((withLibraries ?? libraries).map((l) => l.backend)),
                    libraries: withLibraries ?? libraries,
                    initialSection: section,
                    clientFor: (_) => client,
                  );
                  completed = true;
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      addTearDown(() => expect(completed || result == null, isTrue));
      return result;
    }

    // FILT1. `TvCatalogLayout.filterZoneRows` fixes the zone height so the panel
    // stops resizing as focus walks the rail, and its whole justification is
    // that the number stays above what a full rail needs, so the rail is never
    // the half that scrolls. That is not self-enforcing: the audio-language
    // section made the rail six categories and the constant stayed at what five
    // needed, which silently pushed `Status` off the top of its own viewport,
    // count chip and all, on a rail the user had no reason to suspect scrolled.
    //
    // Asserted through the scroll extent rather than through a height
    // comparison: a category row is taller than `optionRowMinHeight` once its
    // label and chip are laid out, so arithmetic on the constants is exactly
    // the reasoning that went wrong. Zero extent is the property that matters.
    testWidgets('a full rail never scrolls', (tester) async {
      tester.view.physicalSize = const Size(1038, 584);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      // With counts on, so the rail carries the chips this is protecting and not
      // just the labels: a category scrolling away is only a defect because the
      // chip goes with it.
      await openPanel(
        tester,
        selection: const UnifiedCatalogFilterSelection(
          serverIds: {'nas', 'attic'},
          libraryKeys: {'nas:1'},
          watchState: UnifiedWatchFilter.unwatched,
        ),
        // Audiotaal and Leeftijd only join the rail once a server names a
        // value, so the full rail needs a client that names some.
        client: _FilterValuesClient(
          genres: const ['Drama'],
          audioLanguages: const ['eng'],
          contentRatings: const ['12'],
        ),
      );

      final labels = [
        t.unifiedCatalog.filters.status,
        t.unifiedCatalog.filters.genre,
        t.libraries.filterCategories.audioLanguage,
        t.unifiedCatalog.filters.year,
        t.unifiedCatalog.filters.contentRating,
        t.unifiedCatalog.filters.servers,
        t.unifiedCatalog.filters.libraries,
      ];
      // The fixture has to actually produce the full rail, otherwise this test
      // passes by having nothing to clip.
      expect(
        labels.length,
        TvCatalogFilterSection.values.length - 2,
        reason: 'Decennium and the server categories live in the side panel',
      );
      for (final label in labels) {
        expect(find.text(label), findsOneWidget, reason: 'category "$label" missing from the rail');
      }

      final rail = tester.state<ScrollableState>(
        find.ancestor(of: find.text(labels.first), matching: find.byType(Scrollable)).first,
      );
      expect(
        rail.position.maxScrollExtent,
        0,
        reason: 'the category rail scrolls, so at least one category and its active count sit off screen',
      );
    });

    // The other half of FILT1. `filterZoneRows` only decides the height where
    // the surface has room for it: `_zoneHeight` clamps to what it is given, and
    // `setForceTv` puts this panel on windows far shorter than a television. On
    // those the rail overflows whatever the constant says, so the rail carries
    // the same fade the options column has, and this is the case that proves it
    // is wired up rather than merely present in the tree.
    testWidgets('a rail with no room to fit says so instead of cutting flat', (tester) async {
      tester.view.physicalSize = const Size(1038, 460);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await openPanel(tester);

      final status = find.text(t.unifiedCatalog.filters.status);
      final rail = tester.state<ScrollableState>(find.ancestor(of: status, matching: find.byType(Scrollable)).first);
      expect(
        rail.position.maxScrollExtent,
        greaterThan(0),
        reason: 'the surface has to be genuinely too short, otherwise this proves nothing',
      );
      expect(
        find.ancestor(of: status, matching: find.byType(ShaderMask)),
        findsOneWidget,
        reason: 'an overflowing rail cut flat reads as a rendering fault, not as "there is more here"',
      );
    });

    testWidgets('a tick alone changes nothing until Apply', (tester) async {
      await openPanel(tester);
      await _activateByLabel(tester, t.unifiedCatalog.filters.unwatched);
      // Still open, still nothing returned: hoofdstuk 10.6's whole reason for
      // the Apply button is that the grid must not reload per remote click.
      expect(find.text(t.unifiedCatalog.filters.apply), findsOneWidget);
    });

    // The panel has no Close capsule: Menu, Back and Escape already close it,
    // and a third footer button of the same weight as Apply was what made the
    // first render read as a settings dialog. This asserts the surviving
    // contract — backing out does not apply the draft — through the gesture a
    // remote actually uses.
    testWidgets('backing out discards the draft', (tester) async {
      await tester.pumpWidget(_shell((context) => const SizedBox()));
      UnifiedCatalogFilterSelection? result;
      await tester.pumpWidget(
        _shell(
          (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async => result = await showTvCatalogFilterPanel(
                  context,
                  selection: UnifiedCatalogFilterSelection.empty,
                  capabilities: unifiedFilterCapabilitiesFor(libraries.map((l) => l.backend)),
                  libraries: libraries,
                  initialSection: TvCatalogFilterSection.status,
                  clientFor: (_) => null,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await _activateByLabel(tester, t.unifiedCatalog.filters.unwatched);
      await _press(tester, LogicalKeyboardKey.escape);
      expect(find.text(t.unifiedCatalog.filters.apply), findsNothing, reason: 'the panel is gone');
      expect(result, isNull, reason: 'Menu/Back/Escape closes without applying');
    });

    testWidgets('Apply returns exactly what was ticked', (tester) async {
      UnifiedCatalogFilterSelection? result;
      await tester.pumpWidget(
        _shell(
          (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async => result = await showTvCatalogFilterPanel(
                  context,
                  selection: UnifiedCatalogFilterSelection.empty,
                  capabilities: unifiedFilterCapabilitiesFor(libraries.map((l) => l.backend)),
                  libraries: libraries,
                  initialSection: TvCatalogFilterSection.servers,
                  clientFor: (_) => null,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      // Two rows carry this text: the Servers row's label, and the Libraries
      // row's secondary line naming the server its library lives on. The first
      // is the Servers section, which is the one this activates.
      await _activateByLabel(tester, 'NAS');
      await _activateByLabel(tester, t.unifiedCatalog.filters.apply);

      expect(result?.serverIds, {'nas'});
      expect(result?.watchState, UnifiedWatchFilter.all);
    });

    // Hoofdstuk 10.4's capability rule, seen from the panel: a backend that
    // cannot execute a refinement takes that category out of the rail
    // altogether, and one quiet line says something was left out. Greying the
    // category and apologising under it was the first build, and it is what put
    // three dead headings in front of the two categories that still worked.
    testWidgets('a backend that cannot filter omits genre, year and status, not servers', (tester) async {
      await openPanel(
        tester,
        withLibraries: [
          ...libraries,
          (
            serverId: ServerId('shed'),
            serverName: 'Schuur',
            libraryId: '3',
            libraryTitle: 'Archief',
            backend: MediaBackend.local,
          ),
        ],
        section: TvCatalogFilterSection.servers,
      );

      for (final omitted in [
        t.unifiedCatalog.filters.genre,
        t.unifiedCatalog.filters.year,
        t.unifiedCatalog.filters.status,
      ]) {
        expect(find.text(omitted), findsNothing, reason: '$omitted cannot be executed, so it is not offered');
      }
      expect(find.text(t.unifiedCatalog.filters.someUnavailable), findsOneWidget);
      // The source categories are backend-independent — they are executed by
      // leaving a cursor out of the merge — so they stay live.
      expect(find.text(t.unifiedCatalog.filters.servers), findsOneWidget);
      expect(find.text(t.unifiedCatalog.filters.libraries), findsOneWidget);
      expect(find.text('Schuur'), findsWidgets);
      expect(find.text(t.unifiedCatalog.filters.apply), findsOneWidget);
    });

    // The other half of hoofdstuk 10.4's rule, and the reason omitting is safe:
    // a suppressed refinement is not applied, but the user's stored choice
    // survives the round trip, so excluding the server that suppressed it
    // brings both the category and the old selection back.
    testWidgets('an omitted category keeps its stored selection through Apply', (tester) async {
      UnifiedCatalogFilterSelection? result;
      final withPleyaServer = <CatalogLibrary>[
        ...libraries,
        (
          serverId: ServerId('shed'),
          serverName: 'Schuur',
          libraryId: '3',
          libraryTitle: 'Archief',
          backend: MediaBackend.local,
        ),
      ];
      await tester.pumpWidget(
        _shell(
          (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async => result = await showTvCatalogFilterPanel(
                  context,
                  selection: const UnifiedCatalogFilterSelection(
                    genres: {'Comedy'},
                    watchState: UnifiedWatchFilter.unwatched,
                  ),
                  capabilities: unifiedFilterCapabilitiesFor(withPleyaServer.map((l) => l.backend)),
                  libraries: withPleyaServer,
                  initialSection: TvCatalogFilterSection.servers,
                  clientFor: (_) => null,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await _activateByLabel(tester, t.unifiedCatalog.filters.apply);
      await tester.pumpAndSettle();

      expect(result?.genres, {'Comedy'}, reason: 'a suppressed refinement is not applied, but it is not thrown away');
      expect(result?.watchState, UnifiedWatchFilter.unwatched);
    });

    // The two-zone panel's whole traversal contract, on a remote that has no
    // pointer: RIGHT and Select go into the list, LEFT comes back out of it.
    //
    // Worth its own test because the first build deferred the entry to a
    // post-frame callback, and `addPostFrameCallback` does not schedule a
    // frame — on a settled panel, which is exactly what a panel is when the
    // user presses RIGHT, the callback never ran and the press did nothing.
    group('two-zone traversal', () {
      Future<void> open(WidgetTester tester) => openPanel(tester, section: TvCatalogFilterSection.servers);

      String? focusedLabel() => FocusManager.instance.primaryFocus?.debugLabel;

      testWidgets('RIGHT enters the options column', (tester) async {
        await open(tester);
        await _press(tester, LogicalKeyboardKey.arrowRight);
        expect(focusedLabel(), 'TvCatalogFilterOption0');
      });

      testWidgets('Select enters the options column too', (tester) async {
        await open(tester);
        await _press(tester, LogicalKeyboardKey.select);
        expect(focusedLabel(), 'TvCatalogFilterOption0');
      });

      testWidgets('LEFT out of the options returns to the category it belongs to', (tester) async {
        await open(tester);
        await _press(tester, LogicalKeyboardKey.arrowRight);
        await _press(tester, LogicalKeyboardKey.arrowLeft);
        expect(
          focusedLabel(),
          anyOf('TvCatalogFilterRail.servers', 'TvCatalogFilterInitialFocus'),
          reason: 'the active category is Servers, whichever node is carrying it',
        );
      });
    });

    // Opening on a category this source set cannot execute must not leave the
    // initial focus on nothing: the rail falls back to its first entry, which
    // is always one of the two unconditional source categories.
    testWidgets('opening on a suppressed category falls back to the first available one', (tester) async {
      await openPanel(
        tester,
        withLibraries: [
          ...libraries,
          (
            serverId: ServerId('shed'),
            serverName: 'Schuur',
            libraryId: '3',
            libraryTitle: 'Archief',
            backend: MediaBackend.local,
          ),
        ],
        section: TvCatalogFilterSection.genre,
      );

      expect(find.text(t.unifiedCatalog.filters.genre), findsNothing);
      // Servers is first in the rail, so its rows are the ones on the right.
      expect(find.text('Schuur'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });

  group('sort labels', () {
    test('every sort has its own translated label', () {
      final labels = {for (final sort in UnifiedCatalogSort.named) sortLabel(sort)};
      expect(labels, hasLength(UnifiedCatalogSort.named.length), reason: 'no two sorts in a list may read the same');
      expect(UnifiedCatalogSort.values.map(sortLabel).any((l) => l.trim().isEmpty), isFalse);
    });
  });

  group('J15: selected versus focused on a sort/filter option row', () {
    // TvCatalogOptionRow's own doc: "selected and focused are independent:
    // the base says whether this is the answer, the sheen says whether this is
    // where the remote is, and a row carrying both has to read as both." The
    // checkmark is the part of that signal a widget test can see without
    // reading pixels — it must survive a focus change, in both directions.
    bool hasCheckmark(WidgetTester tester, String label) => tester
        .widgetList(
          find.descendant(
            of: find.ancestor(of: find.text(label), matching: find.byType(TvCatalogOptionRow)),
            // The tick, or the direction arrow that stands in its place on a
            // sort that can be turned over.
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Icon &&
                  (widget.icon == Symbols.check_rounded ||
                      widget.icon == Symbols.arrow_downward_rounded ||
                      widget.icon == Symbols.arrow_upward_rounded),
            ),
          ),
        )
        .isNotEmpty;

    // The row's own `Focus` node (FocusableWrapper wraps one per row) —
    // needed so the arrow-down press below is proven to have actually moved
    // focus, not just left both rows' checkmarks unchanged because nothing
    // happened at all.
    bool rowHasFocus(WidgetTester tester, String label) => tester
        .widget<Focus>(find.ancestor(of: find.text(label), matching: find.byType(Focus)).first)
        .focusNode!
        .hasPrimaryFocus;

    testWidgets('the selected row keeps its checkmark after focus moves away from it', (tester) async {
      final capabilities = unifiedFilterCapabilitiesFor(const [MediaBackend.plex]);
      await tester.pumpWidget(
        _shell(
          (context) => ElevatedButton(
            autofocus: true,
            onPressed: () => showTvCatalogSortPanel(
              context,
              selected: UnifiedCatalogSort.titleAsc,
              capabilities: unifiedFilterCapabilitiesFor(const [MediaBackend.plex]),
            ),
            child: const Text('open'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      final selectedRow = tvCatalogSortFieldLabel(UnifiedCatalogSortField.title);
      final otherRow = tvCatalogSortFieldLabel(tvCatalogSortFields.where(capabilities.supportsSort).elementAt(1));
      expect(
        hasCheckmark(tester, selectedRow),
        isTrue,
        reason: 'the selected row starts focused too — both signals present at once',
      );
      expect(hasCheckmark(tester, otherRow), isFalse);

      // Move the remote off the selected row, onto a plain, unselected one.
      await _press(tester, LogicalKeyboardKey.arrowDown);

      expect(
        rowHasFocus(tester, otherRow),
        isTrue,
        reason: 'the press has to have actually moved focus, or the checkmark assertions below prove nothing',
      );

      expect(hasCheckmark(tester, selectedRow), isTrue, reason: 'losing focus must not read as losing the selection');
      expect(
        hasCheckmark(tester, otherRow),
        isFalse,
        reason: 'gaining focus must not read as gaining a selection nobody chose',
      );
    });
  });

  // J14: lege panelsecties. Het register hield deze rij als klasse C aan met
  // als reden dat geen enkel hoofdstuk "een panelsectie" definieert. Die audit
  // keek naar de scope-picker en het contextmenu; het filterpaneel implementeert
  // de invariant wél, in drie stukken die hieronder elk hun eigen test krijgen.
  //
  // Het productgedrag verandert hier niet. Dit is bewijs voor wat er al staat.
  group('J14: empty panel sections', () {
    final libraries = <CatalogLibrary>[
      (
        serverId: ServerId('nas'),
        serverName: 'NAS',
        libraryId: '1',
        libraryTitle: 'Films 4K',
        backend: MediaBackend.plex,
      ),
      (
        serverId: ServerId('attic'),
        serverName: 'Zolder',
        libraryId: '2',
        libraryTitle: 'Movies',
        backend: MediaBackend.jellyfin,
      ),
    ];

    // Plex plus Jellyfin is hoofdstuk 28's canonieke fixture, en die set
    // ondersteunt élke categorie. Dat is precies wat deze rij nodig heeft: een
    // categorie die ondersteund is en tóch nul waarden heeft, zodat "leeg" niet
    // met "niet ondersteund" verward kan worden.
    final capabilities = unifiedFilterCapabilitiesFor(libraries.map((l) => l.backend));

    /// Opens the production panel on [section].
    ///
    /// [genres] null gives a client that never answers (the loading state);
    /// an empty list gives no client at all, which is how a real fan-out that
    /// found nothing looks from here; a non-empty list gives those genres.
    Future<void> open(
      WidgetTester tester, {
      required TvCatalogFilterSection section,
      List<String> genres = const [],
      bool hangs = false,
      bool settle = true,
    }) async {
      // A bare shell first, so a panel from a previous state in the same test
      // is really gone. `OverlaySheetHost` keeps its element across a
      // `pumpWidget` of the same shape, and its entry with it, and the second
      // tap would then land on an overlay instead of on the button.
      await tester.pumpWidget(_shell((context) => const SizedBox()));
      await tester.pumpWidget(
        _shell(
          (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showTvCatalogFilterPanel(
                  context,
                  selection: UnifiedCatalogFilterSelection.empty,
                  capabilities: capabilities,
                  libraries: libraries,
                  initialSection: section,
                  clientFor: (_) => hangs
                      ? _FilterValuesClient(genres: null)
                      : (genres.isEmpty ? null : _FilterValuesClient(genres: genres)),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      if (settle) {
        await tester.pumpAndSettle();
      } else {
        await tester.pump();
        await tester.pump();
      }
    }

    /// Renders the production panel directly, under a maximum size rather than
    /// a fixed one.
    ///
    /// Not through `showTvCatalogFilterPanel` like the test above, and
    /// deliberately: the geometry claim is about the panel's own zone, so the
    /// overlay's entry animation and its viewport-derived sizing are noise that
    /// would have to be identical in both states rather than reasoned about.
    ///
    /// The **maximum** matters more than it looks. A fixed-height box would
    /// hand the zone its height from outside, and then this test passes with
    /// `_zoneHeight` deleted — which is exactly what the negative control
    /// caught on the first attempt. Under a loose constraint the panel's Column
    /// is `MainAxisSize.min`, so a zone that sized itself to its content really
    /// does shrink the panel and pull the footer up, and the assertions below
    /// have something to fail on.
    Future<void> render(WidgetTester tester, {required List<String> genres}) async {
      await tester.pumpWidget(
        _shell(
          (context) => Scaffold(
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900, maxHeight: 500),
                child: TvCatalogFilterPanel(
                  // A fresh State per render. The panel loads its values once,
                  // in `initState`, and has no reason to reload on an update —
                  // so without a distinct key the second render would keep the
                  // first one's genres and never reach the empty state at all.
                  key: ValueKey(genres.join('|')),
                  selection: UnifiedCatalogFilterSelection.empty,
                  capabilities: capabilities,
                  libraries: libraries,
                  initialSection: TvCatalogFilterSection.genre,
                  onApply: (_) {},
                  onClose: () {},
                  clientFor: (_) => genres.isEmpty ? null : _FilterValuesClient(genres: genres),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    /// The zone `_zoneHeight` sizes: the box that holds the rail and the
    /// options together, and the thing that must not resize when a category
    /// turns out to be empty.
    ///
    /// Reached through the `LayoutBuilder` rather than by key, because there is
    /// no key and adding one would be a production change this row does not
    /// need. It is the first `SizedBox` under that builder, which is the one
    /// the height is set on.
    Finder zone() => find.descendant(of: find.byType(LayoutBuilder), matching: find.byType(SizedBox)).first;

    testWidgets('a supported category with no values shows the no-values line, not a void', (tester) async {
      await open(tester, section: TvCatalogFilterSection.genre);

      // The category survives: it is supported, so it is in the rail even
      // though it has nothing to offer right now.
      expect(
        find.text(t.unifiedCatalog.filters.genre),
        findsOneWidget,
        reason: 'an empty value set is not the same as an unexecutable category',
      );
      // And it is still the *active* one. `_resolveInitialSection` falls back
      // only for a category this source set cannot execute; falling back because
      // the values happen to be empty would drop the user somewhere they never
      // asked to be.
      expect(
        find.text(t.unifiedCatalog.filters.noValues),
        findsOneWidget,
        reason: 'the content zone says why it is empty rather than being empty',
      );
      expect(
        find.text(t.unifiedCatalog.filters.someUnavailable),
        findsNothing,
        reason: 'nothing was left out of the rail, so nothing may apologise for it',
      );
      // A control from another category would mean the panel had quietly
      // switched away from genre.
      expect(find.text(t.unifiedCatalog.filters.unwatched), findsNothing, reason: 'no fallback to Status');
    });

    testWidgets('the no-values line is inside the zone, which keeps its size', (tester) async {
      // The same configuration twice, and only the value set differs.
      await render(tester, genres: const ['Drama', 'Komedie']);
      expect(find.text('Drama'), findsOneWidget, reason: 'state A has to really have values, or B proves nothing');
      final filled = tester.getSize(zone());
      final filledApply = tester.getTopLeft(find.text(t.unifiedCatalog.filters.apply));

      final filledPanel = tester.getSize(find.byType(TvCatalogFilterPanel));

      await render(tester, genres: const []);
      expect(find.text(t.unifiedCatalog.filters.noValues), findsOneWidget);
      expect(find.text('Drama'), findsNothing, reason: 'state B really is the empty one');
      final empty = tester.getSize(zone());

      expect(
        tester.getSize(find.byType(TvCatalogFilterPanel)),
        filledPanel,
        reason: 'the panel itself must not shrink around an empty category',
      );

      expect(
        empty.height,
        filled.height,
        reason: 'a panel sized to its active category jumps every time the focus walks the rail',
      );
      // Equal-but-collapsed would pass the line above, so the zone is also
      // checked against what it holds: the note alone is a single line of text,
      // and the zone is several rows tall by contract.
      final note = tester.getSize(find.text(t.unifiedCatalog.filters.noValues));
      expect(empty.height, greaterThan(note.height * 3), reason: 'the zone did not collapse onto its content');

      // The note lives inside that fixed box rather than next to it. Compared
      // edge by edge rather than with `Rect.contains`, which excludes its own
      // right and bottom edge and would fail a note that sits flush against one.
      final zoneRect = tester.getRect(zone());
      final noteRect = tester.getRect(find.text(t.unifiedCatalog.filters.noValues));
      expect(noteRect.top, greaterThanOrEqualTo(zoneRect.top));
      expect(noteRect.bottom, lessThanOrEqualTo(zoneRect.bottom));
      expect(noteRect.left, greaterThanOrEqualTo(zoneRect.left));
      expect(noteRect.right, lessThanOrEqualTo(zoneRect.right));

      // And nothing under the zone moved, which is the part the user sees.
      expect(
        tester.getTopLeft(find.text(t.unifiedCatalog.filters.apply)),
        filledApply,
        reason: 'the footer is where the empty state would push it if the zone gave way',
      );
    });

    testWidgets('loading and no-values are different states, not one blank', (tester) async {
      // The seam already exists: `clientFor` is injectable and
      // `_isLoadingOptions` is set synchronously in initState, so a client that
      // never answers holds the panel in its loading state with no timer.
      await open(tester, section: TvCatalogFilterSection.genre, hangs: true, settle: false);

      expect(find.text(t.common.loading), findsOneWidget);
      expect(
        find.text(t.unifiedCatalog.filters.noValues),
        findsNothing,
        reason: '"there are none" is a different claim from "we have not looked yet"',
      );
    });
  });

  // Fase 1 of the search-and-filters plan: Status gains Actief bezig and, where
  // every backend can run it, Bekeken; Leeftijd is a new category; Audiotaal
  // and Leeftijd stay out of the rail until a server names a value.
  group('fase 1 filter rows', () {
    CatalogLibrary library(String server, MediaBackend backend) =>
        (serverId: ServerId(server), serverName: server, libraryId: '1', libraryTitle: 'Films', backend: backend);
    final mixed = [library('nas', MediaBackend.plex), library('attic', MediaBackend.jellyfin)];
    final jellyfinOnly = [library('attic', MediaBackend.jellyfin)];

    Future<List<UnifiedCatalogFilterSelection>> render(
      WidgetTester tester, {
      required List<CatalogLibrary> libraries,
      required TvCatalogFilterSection section,
      List<String> audioLanguages = const [],
      List<String> contentRatings = const [],
      Size size = const Size(1038, 584),
      Completer<void>? release,
      UnifiedCatalogFilterSelection selection = UnifiedCatalogFilterSelection.empty,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final applied = <UnifiedCatalogFilterSelection>[];
      await tester.pumpWidget(
        _shell(
          (context) => Scaffold(
            body: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: size.width * 0.8, maxHeight: size.height * 0.9),
                child: TvCatalogFilterPanel(
                  selection: selection,
                  capabilities: unifiedFilterCapabilitiesFor(libraries.map((l) => l.backend)),
                  libraries: libraries,
                  initialSection: section,
                  onApply: applied.add,
                  onClose: () {},
                  clientFor: (_) => _FilterValuesClient(
                    genres: const ['Drama'],
                    audioLanguages: audioLanguages,
                    contentRatings: contentRatings,
                    release: release,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return applied;
    }

    testWidgets('Status offers Actief bezig everywhere and Bekeken only without Plex', (tester) async {
      await render(tester, libraries: mixed, section: TvCatalogFilterSection.status);
      expect(find.text(t.unifiedCatalog.filters.unwatched), findsOneWidget);
      expect(find.text(t.unifiedCatalog.filters.inProgress), findsOneWidget);
      expect(find.text(t.unifiedCatalog.filters.watched), findsNothing, reason: 'Plex has no proven watched filter');

      await render(tester, libraries: jellyfinOnly, section: TvCatalogFilterSection.status);
      expect(find.text(t.unifiedCatalog.filters.watched), findsOneWidget);
    });

    testWidgets('Actief bezig applies as the in-progress watch state', (tester) async {
      final applied = await render(tester, libraries: mixed, section: TvCatalogFilterSection.status);
      await _activateByLabel(tester, t.unifiedCatalog.filters.inProgress);
      await _activateByLabel(tester, t.unifiedCatalog.filters.apply);
      expect(applied.single.watchState, UnifiedWatchFilter.inProgress);
    });

    testWidgets('no audio languages and no ratings: neither category, and no apology', (tester) async {
      await render(tester, libraries: jellyfinOnly, section: TvCatalogFilterSection.status);
      expect(find.text(t.libraries.filterCategories.audioLanguage), findsNothing);
      expect(find.text(t.unifiedCatalog.filters.contentRating), findsNothing);
      expect(
        find.text(t.unifiedCatalog.filters.someUnavailable),
        findsNothing,
        reason: 'nothing was withheld by a backend; there was just nothing to offer',
      );
    });

    // M4: the rail used to grow under the eye when the values arrived.
    testWidgets('Audiotaal and Leeftijd hold their rows while loading, and a vanished row hands its focus on', (
      tester,
    ) async {
      final release = Completer<void>();
      await render(tester, libraries: mixed, section: TvCatalogFilterSection.status, release: release);
      expect(find.text(t.libraries.filterCategories.audioLanguage), findsOneWidget);
      expect(find.text(t.unifiedCatalog.filters.contentRating), findsOneWidget);

      Focus.maybeOf(tester.element(find.text(t.unifiedCatalog.filters.contentRating)), scopeOk: true)!.requestFocus();
      await tester.pump();
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'TvCatalogFilterRail.contentRating');

      release.complete();
      await tester.pumpAndSettle();
      expect(find.text(t.libraries.filterCategories.audioLanguage), findsNothing);
      expect(find.text(t.unifiedCatalog.filters.contentRating), findsNothing);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'TvCatalogFilterRail.year');
    });

    testWidgets('Leeftijd lists the server values and applies them as official ratings', (tester) async {
      final applied = await render(
        tester,
        libraries: mixed,
        section: TvCatalogFilterSection.contentRating,
        contentRatings: const ['12', 'PG-13'],
      );
      expect(find.text(t.unifiedCatalog.filters.contentRating), findsOneWidget);
      await _activateByLabel(tester, t.unifiedCatalog.filters.contentRating);
      await _activateByLabel(tester, 'PG-13');
      await _activateByLabel(tester, t.unifiedCatalog.filters.apply);
      expect(applied.single.officialRatings, {'PG-13'});
    });

    // I-A: "12" was ticked with Plex (gb/12) and Jellyfin (12) online; now
    // only Jellyfin answers and names it plain `12`.
    testWidgets('a stored Leeftijd stays ticked and switches off when a server is offline', (tester) async {
      bool ticked(String label) => tester
          .widgetList(
            find.descendant(
              of: find.ancestor(of: find.text(label), matching: find.byType(TvCatalogOptionRow)),
              matching: find.byIcon(Symbols.check_rounded),
            ),
          )
          .isNotEmpty;
      final applied = await render(
        tester,
        libraries: jellyfinOnly,
        section: TvCatalogFilterSection.contentRating,
        contentRatings: const ['12', 'PG-13'],
        selection: const UnifiedCatalogFilterSelection(officialRatings: {'12|gb/12'}),
      );
      await _activateByLabel(tester, t.unifiedCatalog.filters.contentRating);
      expect(ticked('12'), isTrue);
      await _activateByLabel(tester, '12');
      expect(ticked('12'), isFalse);
      await _activateByLabel(tester, t.unifiedCatalog.filters.apply);
      expect(applied.single.officialRatings, isEmpty);
    });

    testWidgets('a stored Leeftijd no reachable server names keeps a row to switch it off', (tester) async {
      final applied = await render(
        tester,
        libraries: jellyfinOnly,
        section: TvCatalogFilterSection.contentRating,
        contentRatings: const ['PG-13'],
        selection: const UnifiedCatalogFilterSelection(officialRatings: {'gb/12'}),
      );
      await _activateByLabel(tester, t.unifiedCatalog.filters.contentRating);
      await _activateByLabel(tester, '12');
      await _activateByLabel(tester, t.unifiedCatalog.filters.apply);
      expect(applied.single.officialRatings, isEmpty);
    });

    for (final size in const [Size(1038, 584), Size(1920, 1080), Size(1440, 900)]) {
      testWidgets('the full rail lays out without overflow at ${size.width.toInt()}x${size.height.toInt()}', (
        tester,
      ) async {
        await render(
          tester,
          libraries: mixed,
          section: TvCatalogFilterSection.contentRating,
          audioLanguages: const ['eng', 'nld'],
          contentRatings: const ['12', '16', 'PG-13'],
          size: size,
        );
        // Leeftijd joins the rail once its values arrive, after the panel has
        // already opened on the first available category.
        await _activateByLabel(tester, t.unifiedCatalog.filters.contentRating);
        expect(tester.takeException(), isNull);
        expect(find.text(t.unifiedCatalog.filters.contentRating), findsOneWidget);
        expect(find.text(t.libraries.filterCategories.audioLanguage), findsOneWidget);
        expect(find.text('PG-13'), findsOneWidget);
      });
    }
  });
}
