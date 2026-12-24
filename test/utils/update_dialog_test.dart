/// The update dialog, driven by a remote (A-27, AN-9). Android adds the page
/// to download from; every other platform keeps the dialog it had.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/focus/input_mode_tracker.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/services/update_service.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/utils/update_dialog.dart';
import 'package:pleya/widgets/dialog_action_button.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import '../test_helpers/prefs.dart';

class _Launcher extends UrlLauncherPlatform {
  _Launcher({required this.browser, this.refuses = false});

  final bool browser;
  final bool refuses;
  final launched = <String>[];

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> canLaunch(String url) async => browser;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    if (refuses) throw PlatformException(code: 'ACTIVITY_NOT_FOUND');
    expect(options.mode, PreferredLaunchMode.externalApplication);
    launched.add(url);
    return true;
  }
}

const _android = {
  'hasUpdate': true,
  'currentVersion': '2.8.1 (470)',
  'latestVersion': '2.8.1 (471)',
  'releaseUrl': 'https://pleya.app/install',
  'downloadAddress': 'pleya.app/install',
};
const _github = {
  'hasUpdate': true,
  'currentVersion': '2.8.1',
  'latestVersion': '2.9.0',
  'releaseUrl': 'https://github.com/example/app/releases/tag/2.9.0',
};

void main() {
  late _Launcher launcher;
  final opener = FocusNode(debugLabel: 'opener');

  void useLauncher(_Launcher value) {
    launcher = value;
    final previous = UrlLauncherPlatform.instance;
    UrlLauncherPlatform.instance = value;
    addTearDown(() => UrlLauncherPlatform.instance = previous);
  }

  setUpAll(() => LocaleSettings.setLocale(AppLocale.nl));
  setUp(() {
    resetSharedPreferencesForTest();
    useLauncher(_Launcher(browser: true));
  });
  tearDown(() => TvDetectionService.debugSetTVOverride(null));
  tearDownAll(opener.dispose);

  Future<void> open(
    WidgetTester tester,
    Map<String, dynamic> info, {
    Size size = const Size(960, 540),
    double textScale = 1,
    bool tv = true,
  }) async {
    TvDetectionService.debugSetTVOverride(tv);
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      TranslationProvider(
        child: InputModeTracker(
          child: MaterialApp(
            theme: monoTheme(dark: true),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
            home: Builder(
              builder: (context) => Center(
                child: TextButton(
                  focusNode: opener,
                  autofocus: true,
                  onPressed: () => showUpdateAvailableDialog(
                    context,
                    info,
                    title: t.update.available,
                    dismissLabel: t.common.later,
                    showSkipVersion: true,
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(opener.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
  }

  String? focusedButton() {
    final context = FocusManager.instance.primaryFocus?.context;
    return context?.findAncestorWidgetOfExactType<DialogActionButton>()?.label;
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  Future<void> focusButton(WidgetTester tester, String label) async {
    for (final key in [LogicalKeyboardKey.arrowRight, LogicalKeyboardKey.arrowDown]) {
      for (var i = 0; i < 3 && focusedButton() != label; i++) {
        await press(tester, key);
      }
    }
    expect(focusedButton(), label);
  }

  for (final (size, scale) in [
    (const Size(960, 540), 1.0),
    (const Size(960, 540), 1.3),
    (const Size(360, 740), 1.0),
    (const Size(360, 740), 1.3),
    (const Size(740, 360), 1.3),
  ]) {
    testWidgets('fits ${size.width}x${size.height} at $scale, and the remote reaches every button', (tester) async {
      await open(tester, _android, size: size, textScale: scale, tv: size.width == 960);
      expect(tester.takeException(), isNull);
      expect(find.textContaining('pleya.app/install'), findsOneWidget);
      final labels = [t.common.later, t.update.skipVersion, t.update.openDownloadPage];
      for (final label in labels) {
        final rect = tester.getRect(find.widgetWithText(DialogActionButton, label));
        expect((Offset.zero & size).contains(rect.topLeft), isTrue, reason: label);
        expect((Offset.zero & size).contains(rect.bottomRight), isTrue, reason: label);
      }

      expect(focusedButton(), t.common.later);
      await focusButton(tester, t.update.skipVersion);
      await focusButton(tester, t.update.openDownloadPage);
      // And back again, whichever way the buttons are laid out.
      for (final key in [LogicalKeyboardKey.arrowLeft, LogicalKeyboardKey.arrowUp]) {
        for (var i = 0; i < 2; i++) {
          await press(tester, key);
        }
      }
      expect(focusedButton(), t.common.later);
    });
  }

  for (final (name, key) in [('Back', LogicalKeyboardKey.goBack), ('Escape', LogicalKeyboardKey.escape)]) {
    testWidgets('$name closes the dialog and the focus returns', (tester) async {
      await open(tester, _android);
      final handled = await tester.sendKeyEvent(key, physicalKey: PhysicalKeyboardKey.escape);
      // What Android does with a Back key nobody took.
      if (!handled) await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('open'), findsOneWidget, reason: 'one press closes one thing');
      expect(opener.hasPrimaryFocus, isTrue);
    });
  }

  testWidgets('Later closes it, opens nothing and remembers nothing', (tester) async {
    await open(tester, _android);
    await press(tester, LogicalKeyboardKey.select);
    expect(find.byType(AlertDialog), findsNothing);
    expect(opener.hasPrimaryFocus, isTrue);
    expect(launcher.launched, isEmpty);
    expect(await UpdateService.getSkippedVersion(), isNull);
  });

  testWidgets('Skip remembers this build', (tester) async {
    await open(tester, _android);
    await focusButton(tester, t.update.skipVersion);
    await press(tester, LogicalKeyboardKey.select);
    expect(find.byType(AlertDialog), findsNothing);
    expect(await UpdateService.getSkippedVersion(), '2.8.1 (471)');
  });

  testWidgets('the download page opens in the browser', (tester) async {
    await open(tester, _android);
    await focusButton(tester, t.update.openDownloadPage);
    await press(tester, LogicalKeyboardKey.select);
    expect(launcher.launched, ['https://pleya.app/install']);
    expect(find.byType(AlertDialog), findsNothing);
    expect(opener.hasPrimaryFocus, isTrue);
  });

  for (final refuses in [false, true]) {
    testWidgets('a TV that cannot open the page says where to go (refuses: $refuses)', (tester) async {
      useLauncher(_Launcher(browser: refuses, refuses: refuses));
      await open(tester, _android);
      await focusButton(tester, t.update.openDownloadPage);
      await press(tester, LogicalKeyboardKey.select);
      expect(find.text(t.update.openDownloadPageFailed(address: 'pleya.app/install')), findsOneWidget);
      expect(focusedButton(), t.update.openDownloadPage);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('without a download address the dialog is the one other platforms had', (tester) async {
    await open(tester, _github, tv: false);
    expect(find.text(t.update.viewRelease), findsOneWidget);
    expect(find.text(t.update.openDownloadPage), findsNothing);
    expect(find.textContaining('pleya.app'), findsNothing);
    expect(tester.widget<AlertDialog>(find.byType(AlertDialog)).scrollable, isFalse);
    expect(focusedButton(), isNull);
    // The first touch only ends keyboard mode.
    await tester.tapAt(const Offset(1, 1));
    await tester.pump();
    await tester.tap(find.text(t.update.viewRelease));
    await tester.pumpAndSettle();
    expect(launcher.launched, [_github['releaseUrl']]);
    expect(find.byType(AlertDialog), findsNothing);
  });
}
