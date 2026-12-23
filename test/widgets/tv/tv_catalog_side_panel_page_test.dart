// The side panel opened as a page of a sheet, the way the wizard for custom
// rows opens it (F1, 23 December 2026): where the ring lands, which keys
// leave it, and what comes back.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/focus/input_mode_tracker.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/library_filter_result.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/media/server_capabilities.dart';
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

/// A server that answers with no values, and only once [release] completes:
/// the page is drawn and focused while the values are still on their way, as
/// on a device.
class _SlowClient implements MediaServerClient {
  _SlowClient(this.release);

  final Completer<void> release;

  @override
  Future<LibraryFilterResult> fetchLibraryFiltersWithValues(String libraryId) async {
    await release.future;
    return const LibraryFilterResult(filters: [], cachedValues: {});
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
    MediaServerClient? client,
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
                              clientFor: (_) => client,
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

  testWidgets('the ring stays on its category when rows above it vanish under it', (tester) async {
    final release = Completer<void>();
    await open(tester, section: TvCatalogFilterSection.servers, client: _SlowClient(release));
    final servers = tvCatalogFilterSectionLabel(TvCatalogFilterSection.servers);
    int rows() => tester.widgetList(find.byType(TvCatalogRailSheetRow)).length;
    final whileLoading = rows();
    expect(focusedRow(tester), servers, reason: 'focused while the values are still loading');

    release.complete();
    await tester.pumpAndSettle();
    expect(rows(), lessThan(whileLoading), reason: 'the placeholder rows are gone');
    expect(focusedRow(tester), servers);
  });

  testWidgets('RIGHT and LEFT on the sort page are edges too', (tester) async {
    await open(tester);
    await press(tester, LogicalKeyboardKey.arrowRight);
    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(find.byType(TvCatalogSidePanel), findsOneWidget);
    expect(result, same(_absent));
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
