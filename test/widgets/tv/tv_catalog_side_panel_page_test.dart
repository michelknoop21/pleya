// The side panel opened as a page of a sheet, the way the wizard for custom
// rows opens it (F1, 23 December 2026): where the ring lands, which keys
// leave it, and what comes back.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/focus/input_mode_tracker.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/services/unified_catalog/unified_catalog_filters.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/widgets/overlay_sheet.dart';
import 'package:pleya/widgets/tv/tv_catalog_filter_model.dart';
import 'package:pleya/widgets/tv/tv_catalog_filter_rail_rows.dart';
import 'package:pleya/widgets/tv/tv_catalog_side_panel.dart';

import '../../test_helpers/golden.dart';
import '../../test_helpers/tv_catalog_fixtures.dart';

const _absent = Object();

void main() {
  setUpAll(() => TvDetectionService.debugSetAppleTVOverride(true));
  tearDownAll(() => TvDetectionService.debugSetAppleTVOverride(null));

  // Two servers that can filter on metadata, so the page asks them for values;
  // no client answers, so Audio language and Age rating lose their rows once
  // the loading ends.
  final libraries = tvGoldenLibraries.take(2).toList();

  Object? result = _absent;

  Future<void> open(
    WidgetTester tester, {
    TvCatalogFilterSection? section,
    UnifiedCatalogFilterSelection selection = UnifiedCatalogFilterSelection.empty,
  }) async {
    result = _absent;
    setGoldenSurfaceSize(tester);
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          theme: monoTheme(dark: true),
          home: InputModeTracker(
            child: OverlaySheetHost(
              child: Scaffold(
                body: Builder(
                  builder: (context) => Center(
                    child: ElevatedButton(
                      onPressed: () async => result = section == null
                          ? await showTvCatalogSortPage(
                              context,
                              selected: UnifiedCatalogSort.recentlyAdded,
                              capabilities: unifiedFilterCapabilitiesFor(libraries.map((l) => l.backend)),
                            )
                          : await showTvCatalogFilterPage(
                              context,
                              selection: selection,
                              capabilities: unifiedFilterCapabilitiesFor(libraries.map((l) => l.backend)),
                              libraries: libraries,
                              section: section,
                              clientFor: (_) => null,
                            ),
                      child: const Text('open'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyDownEvent(key);
    await tester.sendKeyUpEvent(key);
    await tester.pumpAndSettle();
  }

  String? focusedRow(WidgetTester tester) => tester
      .widgetList<TvCatalogRailSheetRow>(find.byType(TvCatalogRailSheetRow))
      .where((row) => row.focusNode.hasPrimaryFocus)
      .map((row) => row.option.label)
      .firstOrNull;

  testWidgets('the ring opens on the category asked for, after the placeholder rows are gone', (tester) async {
    await open(tester, section: TvCatalogFilterSection.servers);
    expect(focusedRow(tester), tvCatalogFilterSectionLabel(TvCatalogFilterSection.servers));
  });

  testWidgets('the sort page opens on the field in force', (tester) async {
    await open(tester);
    expect(focusedRow(tester), isNotNull);
    final row = tester
        .widgetList<TvCatalogRailSheetRow>(find.byType(TvCatalogRailSheetRow))
        .firstWhere((row) => row.focusNode.hasPrimaryFocus);
    expect(row.option.isSelected, isTrue);
  });

  testWidgets('RIGHT and LEFT on the page are edges: nothing closes, nothing is returned', (tester) async {
    await open(tester, section: TvCatalogFilterSection.servers);
    await press(tester, LogicalKeyboardKey.arrowRight);
    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(find.byType(TvCatalogSidePanel), findsOneWidget);
    expect(result, same(_absent));
    expect(focusedRow(tester), tvCatalogFilterSectionLabel(TvCatalogFilterSection.servers));
  });

  testWidgets('a tick and Apply returns the selection ticked', (tester) async {
    await open(tester, section: TvCatalogFilterSection.servers);
    await press(tester, LogicalKeyboardKey.enter);
    expect(focusedRow(tester), 'NAS');
    await press(tester, LogicalKeyboardKey.enter);
    // RIGHT inside a category does not close either, with a draft at stake.
    await press(tester, LogicalKeyboardKey.arrowRight);
    expect(find.byType(TvCatalogSidePanel), findsOneWidget);
    await press(tester, LogicalKeyboardKey.escape);
    expect(focusedRow(tester), t.unifiedCatalog.filters.apply, reason: 'with a draft, back lands on Apply');
    await press(tester, LogicalKeyboardKey.enter);
    expect(find.byType(TvCatalogSidePanel), findsNothing);
    expect((result! as UnifiedCatalogFilterSelection).serverIds, {'nas'});
  });

  testWidgets('back from the page drops the draft and returns nothing', (tester) async {
    await open(tester, section: TvCatalogFilterSection.servers);
    await press(tester, LogicalKeyboardKey.enter);
    await press(tester, LogicalKeyboardKey.enter);
    await press(tester, LogicalKeyboardKey.escape);
    await press(tester, LogicalKeyboardKey.escape);
    expect(find.byType(TvCatalogSidePanel), findsNothing);
    expect(result, isNull);
  });

  testWidgets('a category no server has values for says so', (tester) async {
    await open(tester, section: TvCatalogFilterSection.genre);
    expect(focusedRow(tester), tvCatalogFilterSectionLabel(TvCatalogFilterSection.genre));
    await press(tester, LogicalKeyboardKey.enter);
    expect(find.text(t.unifiedCatalog.filters.noValues), findsOneWidget);
  });
}
