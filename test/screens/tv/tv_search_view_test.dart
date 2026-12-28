/// Zoeken on TV, pumped on its own (DEC-108, mockup 36 A, B and C).
///
/// `SearchScreen` needs a fan-out across live servers to reach; the view takes
/// finished bands and callbacks and owns no provider, which is what lets the
/// contract be asserted without one. The end-to-end path — a real query, real
/// projection, LAND4 between two bands — is in `search_screen_test.dart`.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/screens/tv/tv_search_view.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/widgets/tv/tv_catalog_card.dart';
import 'package:pleya/widgets/tv/tv_catalog_card_rail.dart';
import 'package:pleya/widgets/tv/tv_catalog_empty_state.dart';
import 'package:pleya/widgets/tv/tv_coverage_notice.dart';
import 'package:pleya/widgets/tv/tv_section_header.dart';

TvSearchSection _band(String id, String title, int count, {String? actionLabel, VoidCallback? onAction}) =>
    TvSearchSection(
      id: id,
      title: title,
      itemIds: [for (var i = 0; i < count; i++) '$id-$i'],
      actionLabel: actionLabel,
      onAction: onAction,
      actionFocusNode: onAction == null ? null : FocusNode(debugLabel: 'action.$id'),
      cardBuilder: (context, cell) => TvCatalogCard(
        width: cell.width,
        artwork: const ColoredBox(color: Colors.black),
        title: '$title ${cell.index}',
        meta: '2024  ·  Sciencefiction',
        onSelect: () {},
        focusNode: cell.focusNode,
        onFocusChange: cell.onFocusChange,
        onNavigateUp: cell.onNavigateUp,
        onNavigateDown: cell.onNavigateDown,
        onNavigateLeft: cell.onNavigateLeft,
        onNavigateRight: cell.onNavigateRight,
      ),
    );

// Three bands of a dozen cards each: enough to overflow a 1280x720 viewport
// and actually scroll vertically, which is what SEARCH2 needs to reproduce.
List<TvSearchSection> manySections() => [
  _band('movies', 'Films', 12),
  _band('shows', 'Series', 12),
  _band('recent', 'Onlangs', 12),
];

void main() {
  setUp(() => TvDetectionService.debugSetAppleTVOverride(true));
  tearDown(() => TvDetectionService.debugSetAppleTVOverride(null));

  late GlobalKey<TvSearchViewState> key;

  Future<void> pumpView(
    WidgetTester tester, {
    List<TvSearchSection> sections = const [],
    bool hasQuery = true,
    bool isSearching = false,
    int? totalResultCount,
    String? error,
    VoidCallback? onRetry,
    VoidCallback? onSearchOnRequests,
    int serverCount = 3,
    VoidCallback? onExitTop,
    VoidCallback? onExitLeft,
    bool requestsIncomplete = false,
    bool resultsIncomplete = false,
    VoidCallback? onRetryRequests,
    double fieldHeight = 60,
  }) async {
    key = GlobalKey<TvSearchViewState>();
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          theme: monoTheme(dark: true),
          home: Scaffold(
            body: TvSearchView(
              key: key,
              searchField: SizedBox(height: fieldHeight, key: const Key('field')),
              sections: sections,
              hasQuery: hasQuery,
              isSearching: isSearching,
              totalResultCount: totalResultCount,
              error: error,
              onRetry: onRetry,
              onSearchOnRequests: onSearchOnRequests,
              serverCount: serverCount,
              requestsIncomplete: requestsIncomplete,
              resultsIncomplete: resultsIncomplete,
              onRetryRequests: onRetryRequests,
              onExitLeft: onExitLeft ?? () {},
              onExitTop: onExitTop ?? () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('V33: the answer may not be whole', () {
    testWidgets('over the bands it is one quiet line, the one the kijklijst uses, and no focus stop', (tester) async {
      await pumpView(tester, sections: [_band('movies', 'Films', 4)]);
      expect(find.byType(TvCoverageNotice), findsNothing);

      await pumpView(tester, sections: [_band('movies', 'Films', 4)], resultsIncomplete: true);
      final notice = find.byType(TvCoverageNotice);
      expect(notice, findsOneWidget);
      expect(find.descendant(of: notice, matching: find.text(t.search.resultsIncomplete)), findsOneWidget);
      expect(find.descendant(of: notice, matching: find.byType(Focus)), findsNothing);
      // Above the first band, inside the page: readable without scrolling.
      expect(tester.getTopLeft(notice).dy, lessThan(tester.getTopLeft(find.byType(TvCatalogCardRail)).dy));
      expect(tester.getSize(find.text(t.search.resultsIncomplete)).width, lessThan(tester.getSize(notice).width));
    });

    testWidgets('with nothing found the empty state says it, in place of "no server has it"', (tester) async {
      await pumpView(tester, serverCount: 1);
      expect(find.textContaining(t.search.nothingOnOneServerBody), findsOneWidget);
      await pumpView(tester, resultsIncomplete: true, serverCount: 1);
      expect(find.textContaining(t.search.resultsIncomplete), findsOneWidget);
      expect(find.textContaining(t.search.nothingOnOneServerBody), findsNothing);
    });
  });

  group('36 B: results are catalog cards under a heading', () {
    testWidgets('a section is a band of catalog cards, and its name is a heading (SEARCH1)', (tester) async {
      await pumpView(tester, sections: [_band('movies', 'Films', 4), _band('shows', 'Series', 2)]);

      expect(find.byType(TvCatalogCardRail), findsNWidgets(2));
      expect(find.byType(TvCatalogCard), findsNWidgets(6));
      expect(find.byType(TvSectionHeader), findsNWidgets(2));
    });

    testWidgets('and the heading carries the count, which the focus does not move', (tester) async {
      await pumpView(tester, sections: [_band('movies', 'Films', 4), _band('shows', 'Series', 2)]);

      final headers = tester.widgetList<TvSectionHeader>(find.byType(TvSectionHeader)).toList();
      expect(headers.map((header) => (header.title, header.count)), [('Films', 4), ('Series', 2)]);

      // Move within the first band; the second band's heading is unchanged,
      // which is the whole of SEARCH1: it names a section, not a position.
      tester.widgetList<TvCatalogCard>(find.byType(TvCatalogCard)).first.focusNode!.requestFocus();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();

      final after = tester.widgetList<TvSectionHeader>(find.byType(TvSectionHeader)).toList();
      expect(after.map((header) => (header.title, header.count)), [('Films', 4), ('Series', 2)]);
    });

    testWidgets('the count beside the pill is a statement about the query, not about a band', (tester) async {
      String? label(int? total, {bool hasQuery = true, bool isSearching = false}) =>
          TvSearchViewState.resultCountLabel(hasQuery: hasQuery, isSearching: isSearching, total: total);

      expect(label(14), t.search.resultCount(count: 14));
      expect(label(1), t.search.oneResult);
      expect(label(0), t.search.noResultsShort, reason: '36 C says "geen resultaten" in the pill, not a zero');
      expect(label(14, isSearching: true), isNull, reason: 'a running query has nothing to count yet');
      expect(label(null, hasQuery: false), isNull);
    });
  });

  group('36 B: results still lead to Aanvragen (REQ3)', () {
    testWidgets('a way down from the last band opens Zoek in aanvragen', (tester) async {
      var requested = 0;
      await pumpView(tester, sections: [_band('movies', 'Films', 2)], onSearchOnRequests: () => requested++);

      expect(find.text(t.search.searchOnRequests), findsOneWidget);

      final action = Focus.maybeOf(tester.element(find.text(t.search.searchOnRequests)), scopeOk: true)!;
      action.requestFocus();
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.select);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
      expect(requested, 1);
    });

    testWidgets('without a Seerr the results page offers no way to Aanvragen', (tester) async {
      await pumpView(tester, sections: [_band('movies', 'Films', 2)]);
      expect(find.text(t.search.searchOnRequests), findsNothing);
    });
  });

  group('36 C: nothing found', () {
    testWidgets('names the servers that were searched and offers Aanvragen', (tester) async {
      var requested = 0;
      await pumpView(tester, onSearchOnRequests: () => requested++, serverCount: 3);

      expect(find.text(t.search.nothingOnServersTitle), findsOneWidget);
      expect(find.text(t.search.nothingOnServersBody(count: 3)), findsOneWidget);

      final action = Focus.maybeOf(tester.element(find.text(t.search.searchOnRequests)), scopeOk: true)!;
      action.requestFocus();
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.select);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
      expect(requested, 1);
    });

    testWidgets('one server does not get a number it would read wrong', (tester) async {
      await pumpView(tester, onSearchOnRequests: () {}, serverCount: 1);

      expect(find.text(t.search.nothingOnOneServerBody), findsOneWidget);
    });

    testWidgets('without a Seerr it offers Opnieuw, and without either it offers nothing at all', (tester) async {
      await pumpView(tester, onRetry: () {});
      expect(find.text(t.common.retry), findsOneWidget);
      expect(find.text(t.search.searchOnRequests), findsNothing);

      // A label with no callback behind it would draw a button that does
      // nothing, which is the CAT14 shape: `TvCatalogEmptyState` draws only
      // its button, so an inert one is worse than none.
      await pumpView(tester);
      expect(find.text(t.common.retry), findsNothing);
      expect(find.byType(TvCatalogEmptyState), findsOneWidget);
    });
  });

  testWidgets('36 A: at rest the page is the row of titles, with a way to clear it', (tester) async {
    var cleared = 0;
    await pumpView(
      tester,
      hasQuery: false,
      sections: [
        _band('recent', t.search.recentSearches, 3, actionLabel: t.search.clearHistory, onAction: () => cleared++),
      ],
    );

    expect(find.byType(TvCatalogCardRail), findsOneWidget);
    expect(find.text(t.search.recentSearches), findsOneWidget);

    final action = Focus.maybeOf(tester.element(find.text(t.search.clearHistory)), scopeOk: true)!;
    action.requestFocus();
    await tester.pumpAndSettle();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.select);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
    expect(cleared, 1);
  });

  testWidgets('with nothing searched and nothing opened, the page says what it is for', (tester) async {
    await pumpView(tester, hasQuery: false);

    expect(find.text(t.search.searchYourMedia), findsOneWidget);
    // No action, and deliberately none: the search field above is focusable and
    // is the only thing to do here, so this state is not a page you can be
    // stranded on the way CAT14's was.
    expect(find.byKey(const Key('field')), findsOneWidget);
  });

  testWidgets('focusFirstResult lands on the first band, and says so when there is none', (tester) async {
    await pumpView(tester, sections: [_band('movies', 'Films', 3)]);
    expect(key.currentState!.focusFirstResult(), isTrue);
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'TvSearchCard(movies)(movies-0)');

    // A running query is a body of skeletons: the caller keeps the focus on the
    // field rather than dropping it into a page with nowhere to put it.
    await pumpView(tester, isSearching: true);
    expect(key.currentState!.focusFirstResult(), isFalse);
  });

  testWidgets('UP out of the first band is the search field above it', (tester) async {
    var exits = 0;
    await pumpView(tester, sections: [_band('movies', 'Films', 3)], onExitTop: () => exits++);

    tester.widgetList<TvCatalogCard>(find.byType(TvCatalogCard)).first.focusNode!.requestFocus();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(exits, 1);
  });

  group('LEFT off the one action an error or no-results state has', () {
    // Every sibling empty state on the catalog-language pages wires
    // `onActionNavigateLeft` so LEFT reaches the sidebar — directional
    // traversal cannot cross from this page's content `FocusScope` to that
    // one on its own. These two states drew the button without it: LEFT did
    // nothing on the one state a viewer most wants out of.
    testWidgets('on the error state', (tester) async {
      var exits = 0;
      await pumpView(tester, error: 'boom', onRetry: () {}, onExitLeft: () => exits++);

      final action = Focus.maybeOf(tester.element(find.text(t.common.retry)), scopeOk: true)!;
      action.requestFocus();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expect(exits, 1);
    });

    testWidgets('on the no-results state (36 C)', (tester) async {
      var exits = 0;
      await pumpView(tester, onSearchOnRequests: () {}, onExitLeft: () => exits++);

      final action = Focus.maybeOf(tester.element(find.text(t.search.searchOnRequests)), scopeOk: true)!;
      action.requestFocus();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expect(exits, 1);
    });
  });

  // ---------------------------------------------------------------------------
  // SEARCH2: weggescrolde resultaten mogen niet over de header heen tekenen
  // ---------------------------------------------------------------------------

  group('SEARCH2, the results viewport', () {
    testWidgets('clips at its own top edge', (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await pumpView(tester, sections: manySections());

      final viewport = tester.widget<SingleChildScrollView>(
        find.descendant(of: find.byType(TvSearchView), matching: find.byType(SingleChildScrollView)),
      );

      // Clip.none switches clipping off on every edge, not just the two the
      // focus ring needs. The header sits above this viewport in the same
      // Column and paints first, so anything scrolled past the top edge paints
      // over it.
      expect(viewport.clipBehavior, isNot(Clip.none));
    });

    testWidgets('the clip starts exactly where the search field ends, leaving no seam to scroll through', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await pumpView(tester, sections: manySections());

      final field = tester.getRect(find.byKey(const Key('field')));
      final viewport = tester.getRect(find.byType(SingleChildScrollView));

      // A card's own position does not move when clipBehavior changes:
      // clipping is a paint-time effect, not a layout one, so a scrolled
      // card's `top` stays identical whether or not it is being clipped away.
      // The actual guarantee is structural: the viewport that owns the clip
      // has to start exactly where the search field ends, with no gap a
      // scrolled band could paint through.
      expect(viewport.top, field.bottom);

      // The interaction itself still has to hold up: scrolling a results list
      // long enough to run its first band clean off the top must not throw or
      // leave the tree broken.
      final firstCard = find.byType(TvCatalogCard).first;
      expect(firstCard, findsOneWidget);
      await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -600));
      await tester.pumpAndSettle();
    });
  });

  // REQ-SEARCH-SETTLE: the focus ring reaches a card in the second band by a
  // 200 ms scroll (`FocusableWrapper._scrollIntoView`). Verify read the card's
  // rect right after `focused` turned true and found it 59 px under the
  // screen, mid-flight; the settled tree has it inside. Both halves are pinned
  // so the next red `insideViewport` can be told apart: a scroll that never
  // arrives fails the second expectation, a measurement taken too early only
  // the first.
  group('REQ-SEARCH-SETTLE, scrolling to the first card of the second band', () {
    testWidgets('the card is below the screen while the scroll runs and inside once it has settled', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      // 339 is where the results viewport starts on the Apple TV search page:
      // pill, field and their gaps. Two bands of two cards, as the fixture has.
      await pumpView(
        tester,
        sections: [_band('movies', 'Films', 2), _band('requests', 'Via Aanvragen', 2)],
        fieldHeight: 339,
      );

      final cards = tester.widgetList<TvCatalogCard>(find.byType(TvCatalogCard)).toList();
      final secondBand = find.byWidget(cards[2]);
      expect(key.currentState!.focusFirstResult(), isTrue);
      await tester.pumpAndSettle();

      // Before the move the second band's card sits below the fold, which is
      // what makes the scroll necessary at all.
      expect(tester.getRect(secondBand).bottom, greaterThan(1080));

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(cards[2].focusNode!.hasFocus, isTrue);
      expect(
        tester.getRect(secondBand).bottom,
        greaterThan(1080),
        reason: 'focused, but the 200 ms scroll has barely started',
      );

      await tester.pumpAndSettle();
      final settled = tester.getRect(secondBand);
      expect(settled.top, greaterThanOrEqualTo(0));
      expect(settled.bottom, lessThanOrEqualTo(1080), reason: 'the scroll brought the focused card on screen');
    });
  });

  group('Requests 2.0, 2E: the requests server did not answer', () {
    Future<void> select(WidgetTester tester) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.select);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
    }

    testWidgets(
      'the library results stay, the page says the answer is half, and the retry sits between field and band',
      (tester) async {
        var retried = 0;
        var leftTop = 0;
        await pumpView(
          tester,
          sections: [_band('movies', 'Films', 4)],
          requestsIncomplete: true,
          onRetryRequests: () => retried++,
          onExitTop: () => leftTop++,
        );

        expect(find.byType(TvCatalogCard), findsNWidgets(4));
        expect(find.textContaining(t.seerr.searchIncompleteTitle), findsOneWidget);

        expect(key.currentState!.focusFirstResult(), isTrue);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.pumpAndSettle();
        expect(FocusManager.instance.primaryFocus?.debugLabel, 'TvSearchRequestsRetry');
        expect(leftTop, 0, reason: 'UP from the band reaches the retry before it reaches the field');

        await select(tester);
        expect(retried, 1);

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.pumpAndSettle();
        expect(leftTop, 1);
      },
    );

    testWidgets('a complete answer shows no such line', (tester) async {
      await pumpView(tester, sections: [_band('movies', 'Films', 4)], onRetryRequests: () {});
      expect(find.textContaining(t.seerr.searchIncompleteTitle), findsNothing);
    });

    testWidgets('with no library match either, the empty state does not claim Requests has nothing', (tester) async {
      await pumpView(tester, requestsIncomplete: true, onRetryRequests: () {}, onSearchOnRequests: () {});
      expect(find.textContaining(t.seerr.searchIncomplete), findsOneWidget);
    });
  });
}
