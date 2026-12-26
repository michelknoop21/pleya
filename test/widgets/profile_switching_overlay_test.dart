import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/profiles/profile.dart';
import 'package:pleya/profiles/profile_avatar.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/widgets/pleya_wordmark.dart';
import 'package:pleya/widgets/profile_switching_overlay.dart';

// A-09: the profile-loading comp of the iOS northstar set (DEC-090) on the
// iPhone; every other form factor keeps the spinner with its label.
void main() {
  final iPhone = TargetPlatformVariant.only(TargetPlatform.iOS);
  final kid = Profile.local(id: 'local-kid', displayName: 'Kid', createdAt: DateTime(2026, 1, 1));

  setUp(() {
    LocaleSettings.setLocaleSync(AppLocale.en);
    TvDetectionService.debugSetAppleTVOverride(false);
  });
  tearDown(() => TvDetectionService.debugSetAppleTVOverride(null));

  /// Logical 402x874 at 3x reads as a phone to `PlatformDetector.isPhone`;
  /// 1194x834 at 2x reads as a tablet. The spinner never settles, so the
  /// overlay is pumped past its fade-in rather than settled.
  Future<void> pumpOverlay(
    WidgetTester tester, {
    required Size logical,
    required double ratio,
    Profile? profile,
    VoidCallback? onCancel,
    bool dark = true,
  }) async {
    tester.view.physicalSize = logical * ratio;
    tester.view.devicePixelRatio = ratio;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          theme: monoTheme(dark: dark),
          home: Scaffold(
            body: Stack(
              children: [
                ProfileSwitchingOverlay(
                  profile: profile,
                  onCancel: onCancel,
                  escapeAfter: const Duration(milliseconds: 10),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('on an iPhone the chosen profile loads under the lockup', (tester) async {
    await pumpOverlay(tester, logical: const Size(402, 874), ratio: 3, profile: kid);

    expect(find.byType(PleyaWordmark), findsOneWidget);
    expect(find.text('Kid'), findsOneWidget);
    final avatar = tester.widget<ProfileAvatar>(find.byType(ProfileAvatar));
    expect(avatar.shape, ProfileAvatarShape.roundedSquare);
    expect(find.text(t.profiles.switchingProfile), findsNothing, reason: 'the comp has no label under the spinner');
    expect(
      find.byWidgetPredicate((w) => w is Semantics && w.properties.label == t.profiles.switchingProfile),
      findsOneWidget,
      reason: 'screen readers still hear what is happening',
    );
    expect(tester.getRect(find.byType(PleyaWordmark)).bottom, lessThan(tester.getRect(find.byType(ProfileAvatar)).top));
  }, variant: iPhone);

  testWidgets('the cancel escape still appears in the comp', (tester) async {
    await pumpOverlay(tester, logical: const Size(402, 874), ratio: 3, profile: kid, onCancel: () {});
    await tester.pump(const Duration(milliseconds: 20));

    expect(find.text(t.common.cancel), findsOneWidget);
  }, variant: iPhone);

  testWidgets('without a known target the iPhone keeps the labelled spinner', (tester) async {
    await pumpOverlay(tester, logical: const Size(402, 874), ratio: 3);

    expect(find.byType(PleyaWordmark), findsNothing);
    expect(find.byType(ProfileAvatar), findsNothing);
    expect(find.text(t.profiles.switchingProfile), findsOneWidget);
  }, variant: iPhone);

  for (final dark in [true, false]) {
    testWidgets('the comp ink reads on its background (${dark ? 'dark' : 'light'} theme)', (tester) async {
      await pumpOverlay(tester, logical: const Size(402, 874), ratio: 3, profile: kid, onCancel: () {}, dark: dark);
      await tester.pump(const Duration(milliseconds: 20));

      final barrier = tester.widget<ModalBarrier>(
        find.descendant(of: find.byType(ProfileSwitchingOverlay), matching: find.byType(ModalBarrier)),
      );
      final background = Color.alphaBlend(barrier.color!, monoTheme(dark: dark).scaffoldBackgroundColor);
      final name = tester.widget<Text>(find.text('Kid')).style!.color!;
      final lettering = tester.widget<PleyaWordmark>(find.byType(PleyaWordmark)).letteringColor!;
      final cancel = DefaultTextStyle.of(tester.element(find.text(t.common.cancel))).style.color!;
      for (final ink in [name, lettering, cancel]) {
        expect(_contrast(ink, background), greaterThanOrEqualTo(4.5), reason: '$ink on $background');
      }
    }, variant: iPhone);
  }

  testWidgets('an Android phone keeps the labelled spinner', (tester) async {
    await pumpOverlay(tester, logical: const Size(402, 874), ratio: 3, profile: kid);

    expect(find.byType(PleyaWordmark), findsNothing);
    expect(find.byType(ProfileAvatar), findsNothing);
    expect(find.text(t.profiles.switchingProfile), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('the iPad keeps the labelled spinner', (tester) async {
    await pumpOverlay(tester, logical: const Size(1194, 834), ratio: 2, profile: kid);

    expect(find.byType(PleyaWordmark), findsNothing);
    expect(find.byType(ProfileAvatar), findsNothing);
    expect(find.text(t.profiles.switchingProfile), findsOneWidget);
  }, variant: iPhone);
}

/// WCAG contrast ratio between two opaque colours.
double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}
