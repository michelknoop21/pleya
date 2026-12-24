/// A-27, AN-9 on the shipped TV shell: when the update notice shows, and what
/// it does to the remote. The version file comes from a fake client.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/navigation/profile_navigation_scope.dart';
import 'package:pleya/navigation/tv/tv_destination.dart';
import 'package:pleya/services/android_update_check.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/utils/video_player_route.dart';
import 'package:pleya/widgets/dialog_action_button.dart';
import 'package:pleya/widgets/notice/notice_controller.dart';
import 'package:pleya/widgets/overlay_sheet.dart';

import '../test_helpers/prefs.dart';
import '../test_helpers/tv_main_screen_harness.dart';

void main() {
  late Completer<http.Response> answer;
  late int requests;

  final newer = jsonEncode({
    'versionCode': 471,
    'versionName': '2.8.1',
    'size': 1,
    'sha256': 'ab' * 32,
    'published': '2026-12-28T14:03:09Z',
  });

  setUp(() {
    resetSharedPreferencesForTest();
    SettingsService.resetForTesting();
    LocaleSettings.setLocaleSync(AppLocale.en);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('window_manager'),
      (_) async => null,
    );
    PackageInfo.setMockInitialValues(
      appName: 'Pleya',
      packageName: 'nl.michelknoop.pleya',
      version: '2.8.1',
      buildNumber: '470',
      buildSignature: '',
    );
    TvDetectionService.debugSetTVOverride(true);
    answer = Completer();
    requests = 0;
    AndroidUpdateCheck.debugEnabledOverride = true;
    AndroidUpdateCheck.debugClientFactory = () => MockClient((_) {
      requests++;
      return answer.future;
    });
  });

  tearDown(() {
    TvDetectionService.debugSetTVOverride(null);
    AndroidUpdateCheck.debugEnabledOverride = null;
    AndroidUpdateCheck.debugClientFactory = null;
  });

  Future<void> answerWith(WidgetTester tester, TvMainScreenHarness h, String body) async {
    answer.complete(http.Response(body, 200));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await h.settle();
  }

  // Lets the request's own time limit run out, so no timer outlives the test.
  Future<void> finish(WidgetTester tester, TvMainScreenHarness h) async {
    await tester.pump(const Duration(seconds: 10));
    await h.dispose(tester);
  }

  final notice = find.text(t.update.available);

  testWidgets('the app is up and usable while the check is still waiting', (tester) async {
    final h = await pumpTvMainScreen(tester);
    expect(requests, 1);
    h.shell.onSelectDestination(TvDestinationId.settings);
    await h.settle();
    expect(h.shell.coordinator.active, TvDestinationId.settings);
    expect(notice, findsNothing);
    await finish(tester, h);
  });

  testWidgets('the notice shows, holds the remote, and Back hands the focus back', (tester) async {
    final h = await pumpTvMainScreen(tester);
    h.shell.onFocusNav();
    await h.settle();
    final before = FocusManager.instance.primaryFocus;
    expect(h.shell.navNodes.isFocused(h.shell.coordinator.active.focusKey), isTrue);

    await answerWith(tester, h, newer);
    expect(notice, findsOneWidget);
    String? focused() =>
        FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<DialogActionButton>()?.label;
    expect(focused(), t.common.later);

    // Home finishes loading underneath and asks for the focus.
    h.shell.onFocusContent(restorePreviousFocus: false);
    await h.settle();
    h.shell.onFocusNav();
    await h.settle();
    expect(focused(), t.common.later, reason: 'the remote stays in the dialog');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await h.settle();
    expect(focused(), t.update.skipVersion);

    final handled = await tester.sendKeyEvent(LogicalKeyboardKey.goBack, physicalKey: PhysicalKeyboardKey.escape);
    if (!handled) await tester.binding.handlePopRoute();
    await h.settle();
    expect(notice, findsNothing);
    expect(FocusManager.instance.primaryFocus, before);
    await finish(tester, h);
  });

  testWidgets('it never covers a film: it waits until the player is closed', (tester) async {
    final h = await pumpTvMainScreen(tester);
    final navigator = profileNavigationRegistry.navigator!;
    unawaited(
      navigator.push(
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: kVideoPlayerRouteName),
          builder: (_) => const Scaffold(body: Text('film')),
        ),
      ),
    );
    await h.settle();
    await tester.pump(const Duration(seconds: 1));

    await answerWith(tester, h, newer);
    expect(find.text('film'), findsOneWidget);
    expect(notice, findsNothing);

    navigator.pop();
    await h.settle();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('film'), findsNothing);
    expect(notice, findsOneWidget);
    await finish(tester, h);
  });

  testWidgets('nor a screen on the outer navigator, such as the profile chooser', (tester) async {
    final h = await pumpTvMainScreen(tester);
    unawaited(
      Navigator.of(
        profileNavigationRegistry.navigator!.context,
        rootNavigator: true,
      ).push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('profielen')))),
    );
    await h.settle();
    await tester.pump(const Duration(seconds: 1));
    await answerWith(tester, h, newer);
    expect(notice, findsNothing);
    expect(find.text(t.update.available, skipOffstage: false), findsNothing);
    await finish(tester, h);
  });

  testWidgets('nor an open side panel: it shows once that closes', (tester) async {
    final h = await pumpTvMainScreen(tester);
    final host = tester
        .widgetList<OverlaySheetHost>(find.byType(OverlaySheetHost))
        .firstWhere((host) => host.onOpenChanged != null);
    final panel = OverlaySheetController.of(tester.element(find.byWidget(host.child)));
    unawaited(panel.show<void>(builder: (_) => const Text('paneel')));
    await h.settle();
    await answerWith(tester, h, newer);
    expect(find.text('paneel'), findsOneWidget);
    expect(notice, findsNothing);

    panel.close();
    await h.settle();
    await tester.pump(const Duration(seconds: 1));
    await h.settle();
    expect(find.text('paneel'), findsNothing);
    await h.settle();
    expect(notice, findsOneWidget);
    await finish(tester, h);
  });

  testWidgets('a broken file shows nothing at all', (tester) async {
    final h = await pumpTvMainScreen(tester);
    await answerWith(tester, h, '<html>');
    expect(notice, findsNothing);
    expect(noticeController.visible, isEmpty);
    expect(tester.takeException(), isNull);
    await finish(tester, h);
  });

  testWidgets('with automatic checking off, nothing is asked', (tester) async {
    await tester.runAsync(() async {
      final settings = await SettingsService.getInstance();
      await settings.write(SettingsService.autoCheckUpdatesOnStartup, false);
    });
    final h = await pumpTvMainScreen(tester);
    expect(requests, 0);
    await finish(tester, h);
  });
}
