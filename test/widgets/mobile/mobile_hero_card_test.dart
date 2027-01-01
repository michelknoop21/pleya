import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/unified/canonical_media_identity.dart';
import 'package:pleya/media/unified/unified_media_group.dart';
import 'package:pleya/media/unified/unified_media_source.dart';
import 'package:pleya/media/unified/unified_watch_state.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/providers/watch_state_store.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/theme/mono_tokens.dart';
import 'package:pleya/utils/watch_state_notifier.dart';
import 'package:pleya/widgets/mobile/mobile_hero_actions.dart';
import 'package:pleya/widgets/mobile/mobile_hero_card.dart';
import 'package:pleya/widgets/mobile/mobile_hero_indicator.dart';
import 'package:pleya/widgets/tv/tv_hero_billboard_controls.dart';
import 'package:provider/provider.dart';

import '../../test_helpers/prefs.dart';
import '../../test_helpers/followup_capture.dart';
import '../../test_helpers/golden.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadAppFontsForGoldens);

  setUp(() async {
    resetSharedPreferencesForTest();
    SettingsService.resetForTesting();
    await SettingsService.getInstance();
  });

  UnifiedMediaGroup group(String id, {String title = 'Dune', bool watched = false, bool progress = false}) {
    final source = UnifiedMediaSource.fromItem(
      MediaItem(id: id, backend: .plex, kind: MediaKind.movie, title: title, serverId: 'nas', serverName: 'NAS'),
    );
    return UnifiedMediaGroup(
      groupId: id,
      identity: CanonicalMediaIdentity.movie(title: title, year: null),
      sources: [source],
      representativeSourceKey: source.sourceKey,
      watchState: UnifiedWatchState(
        representativeSourceKey: source.sourceKey,
        isWatched: watched,
        hasActiveProgress: progress,
      ),
    );
  }

  Future<void> pump(WidgetTester tester, Widget hero) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final manager = MultiServerManager();
    final multiServerProvider = MultiServerProvider(manager, DataAggregationService(manager));
    addTearDown(multiServerProvider.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<MultiServerProvider>.value(
        value: multiServerProvider,
        child: MaterialApp(
          theme: monoTheme(dark: true),
          home: Scaffold(body: hero),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('hero shows the shared watched label and removes it for active progress', (tester) async {
    MobileHeroCard card({required bool watched, bool progress = false}) => MobileHeroCard(
      groups: [group('watched', watched: watched, progress: progress)],
      width: 361,
      height: 300,
      onPlay: (_) {},
      onSecondaryAction: (_) {},
    );
    await pump(tester, card(watched: true));
    expect(find.textContaining(t.discover.watched), findsOneWidget);
    await captureFollowup(tester, find.byType(MobileHeroCard), 'hero-watched');
    await pump(tester, card(watched: true, progress: true));
    expect(find.textContaining(t.discover.watched), findsNothing);
    await pump(tester, card(watched: false));
    expect(find.textContaining(t.discover.watched), findsNothing);
  });

  testWidgets('hero displays folder title without year suffix', (tester) async {
    await pump(
      tester,
      MobileHeroCard(
        groups: [group('brothers', title: 'Brothers (2026)')],
        width: 361,
        height: 300,
        onPlay: (_) {},
        onSecondaryAction: (_) {},
      ),
    );
    expect(find.text('Brothers'), findsOneWidget);
    expect(find.text('Brothers (2026)'), findsNothing);
    await captureFollowup(tester, find.byType(MobileHeroCard), 'hero-title-without-year');
  });

  // A-17: the iPad swaps this card for the billboard on a turn and keeps the slide.
  testWidgets('opens on the group it is told to, and falls back to the first', (tester) async {
    final groups = [group('i1', title: 'One'), group('i2', title: 'Two')];
    MobileHeroCard card(String id) => MobileHeroCard(
      key: ValueKey(id),
      groups: groups,
      width: 361,
      height: 220,
      initialGroupId: id,
      onPlay: (_) {},
      onSecondaryAction: (_) {},
    );

    await pump(tester, card('i2'));
    expect(tester.widget<PageView>(find.byType(PageView)).controller?.initialPage, 1);
    expect(find.text('Two'), findsOneWidget);

    await pump(tester, card('gone'));
    expect(tester.widget<PageView>(find.byType(PageView)).controller?.initialPage, 0);
    expect(find.text('One'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('reports the slide it lands on', (tester) async {
    final seen = <String>[];
    await pump(
      tester,
      MobileHeroCard(
        groups: [
          group('i1', title: 'One'),
          group('i2', title: 'Two'),
        ],
        width: 361,
        height: 220,
        onActiveGroupChanged: seen.add,
        onPlay: (_) {},
        onSecondaryAction: (_) {},
      ),
    );

    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1500);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(seen, ['i2']);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('sizes the card to exactly what the caller hands in, radius 14', (tester) async {
    await pump(
      tester,
      MobileHeroCard(groups: [group('i1')], width: 361, height: 220, onPlay: (_) {}, onSecondaryAction: (_) {}),
    );

    final clip = tester.widget<ClipRRect>(find.byType(ClipRRect).first);
    expect(clip.borderRadius, BorderRadius.circular(14));
    final sized = tester.widgetList<SizedBox>(find.byType(SizedBox)).first;
    expect(sized.width, 361);
    expect(sized.height, 220);
  });

  testWidgets('a single group draws no indicator', (tester) async {
    await pump(
      tester,
      MobileHeroCard(groups: [group('i1')], width: 361, height: 220, onPlay: (_) {}, onSecondaryAction: (_) {}),
    );
    expect(find.byType(MobileHeroIndicator), findsNothing);
  });

  testWidgets('more than one group draws the indicator', (tester) async {
    await pump(
      tester,
      MobileHeroCard(
        groups: [group('i1'), group('i2')],
        width: 361,
        height: 220,
        onPlay: (_) {},
        onSecondaryAction: (_) {},
      ),
    );
    expect(find.byType(MobileHeroIndicator), findsOneWidget);
  });

  // DEC-110, hoofdstuk 9.6: the position shows during a change by hand and is
  // gone two seconds later. No permanent dots, none on an automatic advance.
  double opacity(WidgetTester tester) => tester
      .widget<AnimatedOpacity>(
        find.descendant(of: find.byType(MobileHeroIndicator), matching: find.byType(AnimatedOpacity)),
      )
      .opacity;

  MobileHeroCard carousel({double width = 361, double height = 329.25, MobileHeroKeyboardRoute? keyboardRoute}) =>
      MobileHeroCard(
        groups: [
          group('i1', title: 'Dune'),
          group('i2', title: 'Arrival'),
          group('i3', title: 'Sintel'),
        ],
        width: width,
        height: height,
        onPlay: (_) {},
        onSecondaryAction: (_) {},
        keyboardRoute: keyboardRoute,
      );

  int selected(WidgetTester tester) =>
      tester.widget<MobileHeroIndicator>(find.byType(MobileHeroIndicator)).selectedIndex;

  testWidgets('segment indicator: is not there at rest', (tester) async {
    await pump(tester, carousel());
    await tester.pump(const Duration(seconds: 3));
    expect(opacity(tester), 0);
    await captureFollowup(tester, find.byType(Scaffold), 'hero-indicator-rest');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('segment indicator: shows from the first drag and goes two seconds after the slide lands', (
    tester,
  ) async {
    await pump(tester, carousel());
    final finger = await tester.startGesture(tester.getCenter(find.byType(PageView)));
    await finger.moveBy(const Offset(-40, 0));
    await finger.moveBy(const Offset(-200, 0));
    await tester.pump();
    expect(opacity(tester), 1);

    // A finger that stays down keeps it: the hold starts when the change ends.
    await tester.pump(const Duration(seconds: 3));
    expect(opacity(tester), 1);

    await finger.up();
    await tester.pump();
    for (
      var i = 0;
      i < 40 && tester.state<ScrollableState>(find.byType(Scrollable)).position.isScrollingNotifier.value;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(selected(tester), 1);
    await tester.pump(const Duration(milliseconds: 1800));
    expect(opacity(tester), 1);
    await captureFollowup(tester, find.byType(Scaffold), 'hero-indicator-swipe');
    await tester.pump(const Duration(milliseconds: 300));
    expect(opacity(tester), 0);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('segment indicator: a swipe may start on the spot where it hides', (tester) async {
    await pump(tester, carousel());
    final spot = tester.getRect(find.byType(MobileHeroIndicator)).center;
    final finger = await tester.startGesture(spot);
    await finger.moveBy(const Offset(-30, 0));
    await finger.moveBy(const Offset(-240, 0));
    await finger.up();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(selected(tester), 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('segment indicator: a second swipe starts the two seconds again', (tester) async {
    await pump(tester, carousel());
    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1500);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1500);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(selected(tester), 2);
    expect(opacity(tester), 1);
    await tester.pump(const Duration(milliseconds: 1500));
    expect(opacity(tester), 1);
    await tester.pump(const Duration(seconds: 1));
    expect(opacity(tester), 0);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('segment indicator: stays away on an automatic advance', (tester) async {
    await pump(tester, carousel());
    await tester.pump(mobileHeroAutoAdvanceInterval + const Duration(milliseconds: 20));
    for (var i = 0; i < 30; i++) {
      expect(opacity(tester), 0);
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(selected(tester), 1, reason: 'the carousel did advance');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('segment indicator: a keyboard step on the iPad card shows it too', (tester) async {
    await pump(tester, carousel(keyboardRoute: const MobileHeroKeyboardRoute()));
    final state = tester.state<MobileHeroCardState>(find.byType(MobileHeroCard));
    state.focusPlay();
    await tester.pump();
    expect(opacity(tester), 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(selected(tester), 1);
    expect(opacity(tester), 1);
    await tester.pump(const Duration(milliseconds: 2100));
    expect(opacity(tester), 0);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('segment indicator: Reduce Motion: no rotation, and a swipe shows it for the same two seconds', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pump(tester, carousel());
    await tester.pump(mobileHeroAutoAdvanceInterval * 2);
    expect(selected(tester), 0);
    expect(opacity(tester), 0);

    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1500);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(selected(tester), 1);
    expect(opacity(tester), 1);
    await tester.pump(const Duration(milliseconds: 2100));
    expect(opacity(tester), 0);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('segment indicator: VoiceOver gets the slide and its buttons, never the segments', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, carousel());
    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1500);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(opacity(tester), 1);
    expect(find.bySemanticsLabel(RegExp('Arrival')), findsOneWidget);
    expect(
      find.descendant(of: find.byType(MobileHeroIndicator), matching: find.byType(ExcludeSemantics)),
      findsOneWidget,
    );
    semantics.dispose();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a mark reaches the visible slide and its Play action', (tester) async {
    final base = group('i1');
    final copy = base.representativeSource.item.copyWith(serverId: 'attic');
    final slide = base.withSource(UnifiedMediaSource.fromItem(copy));
    UnifiedMediaGroup? played;
    await pump(
      tester,
      ChangeNotifierProvider(
        create: (_) => WatchStateStore(),
        child: MobileHeroCard(
          groups: [slide],
          width: 361,
          height: 220,
          onPlay: (group) => played = group,
          onSecondaryAction: (_) {},
        ),
      ),
    );
    for (final watched in [true, false]) {
      WatchStateNotifier().notifyWatched(item: copy, isNowWatched: watched);
      await tester.pumpAndSettle();
      expect(find.textContaining(t.discover.watched), watched ? findsOneWidget : findsNothing);
      await tester.tap(find.text('Play'));
      expect(played?.watchState.isWatched, watched);
    }
  });

  testWidgets('Play reports the currently visible group', (tester) async {
    UnifiedMediaGroup? played;
    await pump(
      tester,
      MobileHeroCard(
        groups: [
          group('i1', title: 'Dune'),
          group('i2', title: 'Arrival'),
        ],
        width: 361,
        height: 220,
        onPlay: (g) => played = g,
        onSecondaryAction: (_) {},
      ),
    );

    await tester.tap(find.text('Play'));
    expect(played?.groupId, 'i1');
  });

  testWidgets('F5: at the real 393x852 hero height (no more 360pt floor), title/meta/actions are not clipped', (
    tester,
  ) async {
    // 329.25 is `homeHeroHeight`'s own real result for the 393x852
    // reference device (see home_hero_layout_test.dart and the F5 group in
    // mobile_home_screen_test.dart) — shorter than the 220 every other case
    // in this file uses, since removing the 360pt floor let the honest fill
    // win. A summary exercises the tallest column this slide draws without
    // progress (title, meta, summary, play/more-info pill) — a separate,
    // pre-existing horizontal overflow in `MobileHeroActions`'s "minutes
    // left" label at this width is not this finding's concern.
    final source = UnifiedMediaSource.fromItem(
      MediaItem(
        id: 'i1',
        backend: .plex,
        kind: MediaKind.movie,
        title: 'Dune',
        serverId: 'nas',
        serverName: 'NAS',
        summary: 'A noble family becomes embroiled in a war for control of the galaxy\'s most valuable asset.',
        contentRating: '16',
      ),
    );
    final withProgress = UnifiedMediaGroup(
      groupId: 'i1',
      identity: CanonicalMediaIdentity.movie(title: 'Dune', year: null),
      sources: [source],
      representativeSourceKey: source.sourceKey,
      watchState: UnifiedWatchState(representativeSourceKey: source.sourceKey),
    );

    await pump(
      tester,
      MobileHeroCard(groups: [withProgress], width: 361, height: 329.25, onPlay: (_) {}, onSecondaryAction: (_) {}),
    );

    expect(tester.takeException(), isNull);

    final cardTop = tester.getTopLeft(find.byType(MobileHeroCard)).dy;
    final cardBottom = tester.getBottomLeft(find.byType(MobileHeroCard)).dy;

    expect(find.text('Dune'), findsOneWidget, reason: 'title must actually render, not just fit');
    expect(find.textContaining('noble family'), findsOneWidget, reason: 'summary must render');
    expect(find.byType(MobileHeroActions), findsOneWidget);

    for (final finder in [find.text('Dune'), find.textContaining('noble family'), find.byType(MobileHeroActions)]) {
      final top = tester.getTopLeft(finder).dy;
      final bottom = tester.getBottomLeft(finder).dy;
      expect(top, greaterThanOrEqualTo(cardTop), reason: '$finder must not be pushed above the card');
      expect(bottom, lessThanOrEqualTo(cardBottom), reason: '$finder must not be pushed past the card, i.e. clipped');
    }
  });

  testWidgets('an empty group list renders an empty box without throwing', (tester) async {
    await pump(
      tester,
      MobileHeroCard(groups: const [], width: 361, height: 220, onPlay: (_) {}, onSecondaryAction: (_) {}),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('gaining a second group after the first build restarts auto-advance', (tester) async {
    await pump(
      tester,
      MobileHeroCard(
        groups: [group('i1', title: 'Dune')],
        width: 361,
        height: 220,
        onPlay: (_) {},
        onSecondaryAction: (_) {},
      ),
    );

    // Same tree shape and slot, so this updates MobileHeroCard's existing
    // State rather than remounting it — an update, not a new widget.
    await pump(
      tester,
      MobileHeroCard(
        groups: [
          group('i1', title: 'Dune'),
          group('i2', title: 'Arrival'),
        ],
        width: 361,
        height: 220,
        onPlay: (_) {},
        onSecondaryAction: (_) {},
      ),
    );

    await tester.pump(mobileHeroAutoAdvanceInterval + const Duration(milliseconds: 50));
    await tester.pump(tokens(tester.element(find.byType(MobileHeroCard))).normal);

    expect(find.text('Arrival'), findsOneWidget);
  });

  testWidgets('a disabled TickerMode stops the auto-advance timer', (tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final manager = MultiServerManager();
    final multiServerProvider = MultiServerProvider(manager, DataAggregationService(manager));
    addTearDown(multiServerProvider.dispose);

    Widget buildTree(bool enabled) => ChangeNotifierProvider<MultiServerProvider>.value(
      value: multiServerProvider,
      child: MaterialApp(
        theme: monoTheme(dark: true),
        home: Scaffold(
          body: TickerMode(
            enabled: enabled,
            child: MobileHeroCard(
              groups: [
                group('i1', title: 'Dune'),
                group('i2', title: 'Arrival'),
              ],
              width: 361,
              height: 220,
              onPlay: (_) {},
              onSecondaryAction: (_) {},
            ),
          ),
        ),
      ),
    );

    await tester.pumpWidget(buildTree(true));
    await tester.pump();

    await tester.pumpWidget(buildTree(false));
    await tester.pump();

    // Muted, not stopped: a Ticker under a disabled TickerMode still exists,
    // it just never receives frames — so a still-scheduled animateToPage
    // would sit frozen at its start value rather than fail visibly. Checking
    // here would pass by accident whether or not the timer was cancelled.
    // Re-enabling and letting any such frozen animation catch up is the
    // signal that actually distinguishes the two: a `Timer.periodic` the fix
    // never cancelled would have queued that animation while muted, and it
    // completes the moment ticking resumes.
    await tester.pump(mobileHeroAutoAdvanceInterval + const Duration(milliseconds: 50));
    await tester.pumpWidget(buildTree(true));
    await tester.pump();
    await tester.pump(tokens(tester.element(find.byType(MobileHeroCard))).normal);

    expect(find.text('Dune'), findsOneWidget, reason: 'off-screen: no advance should have happened');
    expect(find.text('Arrival'), findsNothing);
  });

  // The carousel's upper bound on a 320 wide phone.
  testWidgets('segment indicator: twelve titles stay inside a 288 wide card', (tester) async {
    await pump(
      tester,
      // Smaller text, because the test font makes the button row too wide.
      MediaQuery(
        data: const MediaQueryData(size: Size(393, 852), textScaler: TextScaler.linear(0.6)),
        child: Align(
          alignment: Alignment.topLeft,
          child: MobileHeroCard(
            groups: [for (var i = 0; i < 12; i++) group('i$i')],
            width: 288,
            height: 260,
            onPlay: (_) {},
            onSecondaryAction: (_) {},
          ),
        ),
      ),
    );
    final card = tester.getRect(find.byType(MobileHeroCard));
    final row = tester.getRect(find.byType(TvHeroSegmentIndicator));
    expect(row.left, card.left + 16);
    expect(row.right, lessThanOrEqualTo(card.right - 16 + 0.01));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
