import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/focus/input_mode_tracker.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/screens/settings/licenses_screen.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/utils/bundled_licenses.dart';
import 'package:pleya/utils/platform_detector.dart';

void main() {
  tearDown(() {
    TvDetectionService.debugSetAppleTVOverride(null);
    LicenseRegistry.reset();
  });

  // One test: the screen loads its list once per run, in the zone that asks.
  testWidgets('Up and Down read a licence to the end of the GPL', (tester) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    LicenseRegistry.reset();
    registerBundledLicenses();

    for (final (name, platform, appleTv) in [
      ('Apple TV', TargetPlatform.iOS, true),
      ('Android TV', TargetPlatform.android, false),
      ('a desktop keyboard', TargetPlatform.macOS, false),
    ]) {
      debugDefaultTargetPlatformOverride = platform;
      TvDetectionService.debugSetAppleTVOverride(appleTv);
      await tester.pumpWidget(
        TranslationProvider(
          child: MaterialApp(
            key: ValueKey(name),
            theme: monoTheme(dark: true),
            home: const InputModeTracker(child: LicensesScreen()),
          ),
        ),
      );
      // Loading the texts is real file work, outside the fake clock.
      for (var i = 0; i < 40 && find.byType(ListTile).evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump();
      }
      Future<void> press(LogicalKeyboardKey key) async {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
      }

      final title = find.text('mpv');
      await press(LogicalKeyboardKey.arrowDown);
      await tester.scrollUntilVisible(title, 300, scrollable: find.byType(Scrollable).first);
      Focus.of(tester.element(title)).requestFocus();
      await tester.pumpAndSettle();
      await press(LogicalKeyboardKey.enter);
      expect(find.textContaining('mpv is a fork of mplayer2'), findsOneWidget);

      ScrollPosition position() => tester.state<ScrollableState>(find.byType(Scrollable).first).position;
      expect(position().pixels, 0);

      await press(LogicalKeyboardKey.arrowDown);
      final once = position().pixels;
      expect(once, inExclusiveRange(0, 1080), reason: '$name: a press keeps some of the text on screen');
      await press(LogicalKeyboardKey.arrowUp);
      expect(position().pixels, 0);

      // Holding the key, as the remote repeats it, for as long as the text
      // moves. A licence below the screen is only measured once it comes near.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
      for (var i = 0, still = 0; i < 400 && still < 5; i++) {
        final before = position().pixels;
        await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowDown);
        // The engine repeats every 80 ms; five frames at 60 Hz.
        for (var frame = 0; frame < 5; frame++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        still = position().pixels == before ? still + 1 : 0;
      }
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();

      final end = find.textContaining('why-not-lgpl.html');
      expect(end, findsOneWidget, reason: '$name: the last lines of GPL-3.0');
      expect(tester.getRect(end).bottom, lessThanOrEqualTo(1080));

      // Back still returns to the list.
      await press(LogicalKeyboardKey.escape);
      expect(find.textContaining('why-not-lgpl.html'), findsNothing);
      expect(title, findsOneWidget);
    }
    debugDefaultTargetPlatformOverride = null;
  });
}
