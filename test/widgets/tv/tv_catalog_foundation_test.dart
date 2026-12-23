import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:pleya/focus/dpad_navigator.dart';
import 'package:pleya/focus/input_mode_tracker.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/services/unified_catalog/unified_catalog_filters.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/widgets/overlay_sheet.dart';
import 'package:pleya/widgets/overlay_sheet_geometry.dart';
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

    /// Any panel at all, opened the way every remote-driven launcher opens
    /// one. Until F1 (22 December 2026) these cases borrowed the sort panel for
    /// it; what they prove is the restore in `OverlaySheetController`, which
    /// does not care what the panel holds, so the panel here holds two rows and
    /// nothing else.
    Future<String?> showProbePanel(BuildContext context) {
      final initialFocusNode = FocusNode(debugLabel: 'ProbePanelInitialFocus');
      return OverlaySheetController.showAdaptive<String>(
        context,
        presentation: OverlaySheetPresentation.panel,
        initialFocusNode: initialFocusNode,
        restoreLauncherFocus: true,
        builder: (sheetContext) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TvCatalogOptionRow(
              label: 'choose',
              isSelected: false,
              scale: 1,
              focusNode: initialFocusNode,
              onPressed: () => OverlaySheetController.closeAdaptive(sheetContext, 'chosen'),
            ),
            TvCatalogOptionRow(
              label: t.common.close,
              isSelected: false,
              scale: 1,
              onPressed: () => OverlaySheetController.closeAdaptive(sheetContext, null),
            ),
          ],
        ),
      ).whenComplete(initialFocusNode.dispose);
    }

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

    testWidgets('closing a panel hands focus back to the launcher', (tester) async {
      await pumpLauncher(tester, open: showProbePanel);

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
      String? chosen;
      await pumpLauncher(tester, open: (context) async => chosen = await showProbePanel(context));

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await _activateByLabel(tester, 'choose');

      expect(chosen, 'chosen');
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
                          onPressed: () => showProbePanel(context),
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
    //
    // Two rows pumped on their own since F1 (22 December 2026): the sort panel
    // that used to carry them here is gone, and the claim is about the row.
    bool hasCheckmark(WidgetTester tester, String label) => tester
        .widgetList(
          find.descendant(
            of: find.ancestor(of: find.text(label), matching: find.byType(TvCatalogOptionRow)),
            matching: find.byIcon(Symbols.check_rounded),
          ),
        )
        .isNotEmpty;

    testWidgets('the selected row keeps its checkmark after focus moves away from it', (tester) async {
      const selectedRow = 'selected';
      const otherRow = 'other';
      final selectedNode = FocusNode(debugLabel: 'selectedRow');
      final otherNode = FocusNode(debugLabel: 'otherRow');
      addTearDown(selectedNode.dispose);
      addTearDown(otherNode.dispose);

      await tester.pumpWidget(
        _shell(
          (context) => Scaffold(
            body: Center(
              child: SizedBox(
                width: 400,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TvCatalogOptionRow(
                      label: selectedRow,
                      isSelected: true,
                      scale: 1,
                      focusNode: selectedNode,
                      onNavigateDown: otherNode.requestFocus,
                      onPressed: () {},
                    ),
                    TvCatalogOptionRow(
                      label: otherRow,
                      isSelected: false,
                      scale: 1,
                      focusNode: otherNode,
                      onNavigateUp: selectedNode.requestFocus,
                      onPressed: () {},
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      selectedNode.requestFocus();
      await tester.pumpAndSettle();

      expect(selectedNode.hasPrimaryFocus, isTrue);
      expect(
        hasCheckmark(tester, selectedRow),
        isTrue,
        reason: 'the selected row starts focused too — both signals present at once',
      );
      expect(hasCheckmark(tester, otherRow), isFalse);

      // Move the remote off the selected row, onto a plain, unselected one.
      await _press(tester, LogicalKeyboardKey.arrowDown);

      expect(
        otherNode.hasPrimaryFocus,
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
}
