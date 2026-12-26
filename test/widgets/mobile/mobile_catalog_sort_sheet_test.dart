/// The phone's sort sheet: what a source can run, every row readable, and on the
/// smallest phone every row reachable.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/services/unified_catalog/unified_catalog_query.dart';
import 'package:pleya/media/library_menu_definition.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/services/unified_catalog/unified_catalog_filters.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/widgets/mobile/mobile_catalog_sort_sheet.dart';
import 'package:pleya/widgets/overlay_sheet.dart';

Future<void> _openSheet(WidgetTester tester, List<MediaBackend> backends, Size size, {MediaKind? kind}) async {
  LocaleSettings.setLocaleSync(AppLocale.en);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: monoTheme(dark: true),
      home: OverlaySheetHost(
        child: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () => showMobileCatalogSortSheet(
              context,
              current: UnifiedCatalogSort.titleAsc,
              capabilities: unifiedFilterCapabilitiesFor(backends, kind: kind),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

void main() {
  String label(UnifiedCatalogSortField field) => librarySortFieldLabel(field);

  testWidgets('Pleya Server offers the year and not the release date', (tester) async {
    await _openSheet(tester, [MediaBackend.pleyaServer], const Size(393, 852));
    expect(find.text(label(UnifiedCatalogSortField.year)), findsOneWidget);
    expect(find.text(label(UnifiedCatalogSortField.releaseDate)), findsNothing);
  });

  testWidgets('one row per field of the shared menu, in its order', (tester) async {
    await _openSheet(tester, [MediaBackend.plex], const Size(393, 1600));
    final offered = librarySortMenu.where(unifiedFilterCapabilitiesFor([MediaBackend.plex]).supportsSort).toList();
    expect(offered.length, greaterThan(9), reason: 'more than the nine named sorts the sheet had');
    final tops = [for (final field in offered) tester.getTopLeft(find.text(label(field))).dy];
    expect(tops, [...tops]..sort());
  });

  testWidgets('another field takes its own direction, the current one turns round', (tester) async {
    UnifiedCatalogSort? chosen;
    Future<void> open(UnifiedCatalogSort current) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: monoTheme(dark: true),
          home: Scaffold(
            body: MobileCatalogSortSheet(
              current: current,
              capabilities: unifiedFilterCapabilitiesFor([MediaBackend.plex]),
              onChosen: (sort) => chosen = sort,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await open(UnifiedCatalogSort.titleAsc);
    await tester.tap(find.text(label(UnifiedCatalogSortField.addedAt)));
    expect(chosen, UnifiedCatalogSort.recentlyAdded, reason: 'newest first is how Added starts');
    await tester.tap(find.text(label(UnifiedCatalogSortField.title)));
    expect(chosen, UnifiedCatalogSort.titleDesc, reason: 'the current row turns round');
  });

  testWidgets('Alle series lists Latest episode, Alle films does not', (tester) async {
    await _openSheet(tester, [MediaBackend.plex, MediaBackend.jellyfin], const Size(393, 852), kind: MediaKind.show);
    expect(find.text(t.unifiedCatalog.sort.latestEpisode), findsOneWidget);

    await _openSheet(tester, [MediaBackend.plex, MediaBackend.jellyfin], const Size(393, 852), kind: MediaKind.movie);
    expect(find.text(t.unifiedCatalog.sort.latestEpisode), findsNothing);
  });

  for (final size in const [Size(320, 568), Size(568, 320)]) {
    testWidgets('every row is reachable on $size without an overflow', (tester) async {
      await _openSheet(tester, [MediaBackend.plex], size);
      expect(tester.takeException(), isNull);
      final last = librarySortMenu.lastWhere(unifiedFilterCapabilitiesFor([MediaBackend.plex]).supportsSort);
      await tester.scrollUntilVisible(
        find.text(label(last)),
        80,
        scrollable: find.descendant(of: find.byType(MobileCatalogSortSheet), matching: find.byType(Scrollable)),
      );
      expect(find.text(label(last)).hitTestable(), findsOneWidget);
    });
  }
}
