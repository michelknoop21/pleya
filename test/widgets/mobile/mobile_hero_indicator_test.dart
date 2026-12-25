import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/theme/mono_tokens.dart';
import 'package:pleya/widgets/mobile/mobile_hero_indicator.dart';
import 'package:pleya/widgets/tv/tv_hero_billboard_controls.dart';

void main() {
  Future<void> pump(WidgetTester tester, Widget indicator) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: monoTheme(dark: true),
        home: Scaffold(body: indicator),
      ),
    );
  }

  test('ships the transient segment indicator (DEC-110)', () {
    expect(mobileHeroIndicatorStyleDefault, HeroIndicatorStyle.transientSegment);
    expect(const MobileHeroIndicator(count: 2, selectedIndex: 0).style, HeroIndicatorStyle.transientSegment);
  });

  testWidgets('draws nothing for a single slide', (tester) async {
    await pump(tester, const MobileHeroIndicator(count: 1, selectedIndex: 0));
    expect(find.byType(TvHeroSegmentIndicator), findsNothing);
  });

  Finder segments() => find.descendant(of: find.byType(TvHeroSegmentIndicator), matching: find.byType(DecoratedBox));

  // Hoofdstuk 9.6, the drawing of the tvOS billboard: equal bars, not dots.
  testWidgets('draws equal segments and marks the slide on screen by brightness', (tester) async {
    await pump(tester, const Align(child: MobileHeroIndicator(count: 5, selectedIndex: 1, isAdvancing: true)));
    expect(segments(), findsNWidgets(5));
    for (var i = 0; i < 5; i++) {
      expect(tester.getSize(segments().at(i)), const Size(18, 3));
      if (i > 0) expect(tester.getTopLeft(segments().at(i)).dx - tester.getTopRight(segments().at(i - 1)).dx, 6);
      final color = (tester.widget<DecoratedBox>(segments().at(i)).decoration as BoxDecoration).color!;
      expect(color, Colors.white.withValues(alpha: i == 1 ? 1 : 0.34));
    }
  });

  testWidgets('is dark in the light theme, where the scrim under it is light', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: monoTheme(dark: false),
        home: const Scaffold(body: MobileHeroIndicator(count: 2, selectedIndex: 0, isAdvancing: true)),
      ),
    );
    expect(
      (tester.widget<DecoratedBox>(segments().first).decoration as BoxDecoration).color,
      monoTheme(dark: false).extension<MonoTokens>()!.onArtwork,
    );
  });

  // The carousel's upper bound on the narrowest phone: 320 less twice 16
  // outside the card and twice 16 inside it.
  testWidgets('twelve segments narrow together to fit 256', (tester) async {
    await pump(
      tester,
      const Align(
        child: SizedBox(width: 256, child: MobileHeroIndicator(count: 12, selectedIndex: 11, isAdvancing: true)),
      ),
    );
    expect(tester.takeException(), isNull);
    final widths = {for (var i = 0; i < 12; i++) tester.getSize(segments().at(i)).width.toStringAsFixed(3)};
    expect(widths, {((256 - 11 * 6) / 12).toStringAsFixed(3)});
  });

  testWidgets('the retired dots draw one dot per slide', (tester) async {
    await pump(tester, const MobileHeroIndicator(count: 4, selectedIndex: 1, style: HeroIndicatorStyle.persistentDots));
    expect(find.byType(AnimatedContainer), findsNWidgets(4));
  });

  testWidgets('persistentDots stays visible without an in-flight advance', (tester) async {
    await pump(tester, const MobileHeroIndicator(count: 3, selectedIndex: 0, style: HeroIndicatorStyle.persistentDots));
    final opacity = tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity));
    expect(opacity.opacity, 1);
  });

  testWidgets('transientSegment hides outside an in-flight advance', (tester) async {
    await pump(
      tester,
      const MobileHeroIndicator(count: 3, selectedIndex: 0, style: HeroIndicatorStyle.transientSegment),
    );
    final opacity = tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity));
    expect(opacity.opacity, 0);
  });

  testWidgets('Reduce Motion shows and hides it without a fade', (tester) async {
    Widget at({required bool on, required int index}) => MediaQuery(
      data: const MediaQueryData(disableAnimations: true),
      child: MobileHeroIndicator(count: 3, selectedIndex: index, isAdvancing: on),
    );
    await pump(tester, at(on: false, index: 0));
    await pump(tester, at(on: true, index: 1));
    // No time passes: a running fade would not be there yet.
    await tester.pump();
    expect(
      tester
          .widget<FadeTransition>(
            find.descendant(of: find.byType(AnimatedOpacity), matching: find.byType(FadeTransition)),
          )
          .opacity
          .value,
      1,
    );
  });
}
