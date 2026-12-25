import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/profiles/active_profile_provider.dart';
import 'package:pleya/profiles/profile.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/screens/main_screen.dart';
import 'package:pleya/screens/profile/profile_switch_screen.dart';
import 'package:pleya/screens/tv/tv_profile_gate.dart';
import 'package:pleya/screens/tv/tv_root_shell.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/services/system_shelf_service.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:provider/provider.dart';

import '../test_helpers/prefs.dart';
import '../test_helpers/tv_main_screen_harness.dart';

// A-02 step 1 (F3): coming back to the app asks who is watching, offline too,
// and nothing starts behind that question.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final kid = Profile.local(id: 'local-kid', displayName: 'Kid', createdAt: DateTime(2026, 2));

  setUp(() {
    resetSharedPreferencesForTest();
    SettingsService.resetForTesting();
    LocaleSettings.setLocaleSync(AppLocale.en);
    TvDetectionService.debugSetAppleTVOverride(true);
    MainScreen.debugAskProfileOnResume = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('window_manager'),
      (_) async => null,
    );
  });

  tearDown(() {
    MainScreen.debugAskProfileOnResume = null;
    TvDetectionService.debugSetAppleTVOverride(null);
    SystemShelfService().onShelfItemTap = null;
  });

  Future<void> requireOnOpen(WidgetTester tester) => tester.runAsync(() async {
    final settings = await SettingsService.getInstance();
    await settings.write(SettingsService.requireProfileSelectionOnOpen, true);
  });

  void leave(WidgetTester tester) {
    for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
  }

  void comeBack(WidgetTester tester) {
    for (final state in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
  }

  Future<void> settle(TvMainScreenHarness h) async {
    for (var i = 0; i < 4; i++) {
      await h.tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await h.settle();
    }
  }

  ActiveProfileProvider active(TvMainScreenHarness h) => Provider.of<ActiveProfileProvider>(
    h.tester.element(find.byType(TvRootShell, skipOffstage: false)),
    listen: false,
  );

  int shelfLookups(TvMainScreenHarness h) =>
      (Provider.of<MultiServerProvider>(h.tester.element(find.byType(TvRootShell, skipOffstage: false)), listen: false)
              as FakeTvMultiServer)
          .clientLookups
          .where((id) => id == 'shelf')
          .length;

  Future<void> choose(TvMainScreenHarness h, Profile profile) async {
    h.tester.widget<TvProfileGate>(find.byType(TvProfileGate)).onSelect(profile);
    await settle(h);
    await h.tester.pump(const Duration(milliseconds: 500));
  }

  // Unmounts and lets the screen's own short timers run out.
  Future<void> finish(TvMainScreenHarness h) async {
    await h.dispose(h.tester);
    await h.tester.pump(const Duration(seconds: 10));
  }

  for (final offline in [false, true]) {
    testWidgets('a resume asks who is watching (${offline ? 'offline' : 'online'})', (tester) async {
      await requireOnOpen(tester);
      final h = await pumpTvMainScreen(tester, otherProfiles: [kid]);
      h.offline.set(true);
      if (!offline) h.offline.set(false);
      await settle(h);

      leave(tester);
      comeBack(tester);
      // A second round before the first one is answered does not stack another.
      leave(tester);
      comeBack(tester);
      await settle(h);
      expect(find.byType(TvProfileGate, skipOffstage: false), findsOneWidget);
      expect(ProfileSwitchScreen.gateOpen.value, isTrue);

      await choose(h, active(h).profiles.firstWhere((p) => p.id == kid.id));
      expect(find.byType(TvProfileGate), findsNothing);
      expect(active(h).activeId, kid.id);
      await finish(h);
    });
  }

  testWidgets('a resume does not ask with the setting off', (tester) async {
    final h = await pumpTvMainScreen(tester, otherProfiles: [kid]);
    h.offline.set(true);
    await settle(h);
    leave(tester);
    comeBack(tester);
    await settle(h);
    expect(find.byType(TvProfileGate), findsNothing);
    await finish(h);
  });

  testWidgets('a shelf link waits for the answer and opens for the same profile', (tester) async {
    await requireOnOpen(tester);
    final h = await pumpTvMainScreen(tester, otherProfiles: [kid]);
    h.offline.set(true);
    await settle(h);
    final tap = SystemShelfService().onShelfItemTap!;

    // The tap that brings the app back arrives before the resume.
    leave(tester);
    tap(const ShelfDeepLink('pleya_shelf_1'));
    comeBack(tester);
    await settle(h);
    expect(find.byType(TvProfileGate), findsOneWidget);
    expect(shelfLookups(h), 0);

    await choose(h, active(h).active!);
    expect(shelfLookups(h), 1);
    await finish(h);
  });

  testWidgets('a shelf link of the previous profile goes when another is chosen', (tester) async {
    await requireOnOpen(tester);
    final h = await pumpTvMainScreen(tester, otherProfiles: [kid]);
    h.offline.set(true);
    await settle(h);
    final tap = SystemShelfService().onShelfItemTap!;
    leave(tester);
    comeBack(tester);
    await settle(h);
    tap(const ShelfDeepLink('pleya_shelf_1'));
    await settle(h);
    await choose(h, active(h).profiles.firstWhere((p) => p.id == kid.id));
    expect(active(h).activeId, kid.id);
    expect(shelfLookups(h), 0);
    await finish(h);
  });

  for (final (who, other, opens) in [('the same profile', false, 1), ('another profile', true, 0)]) {
    testWidgets('a link the app was started with, and $who chosen before it was read', (tester) async {
      const channel = MethodChannel('com.pleya/system_shelf');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        channel,
        (call) async => call.method == 'getInitialDeepLink' ? 'pleya_shelf_1' : null,
      );
      SystemShelfService.debugForceTopShelf = true;
      addTearDown(() {
        SystemShelfService.debugForceTopShelf = false;
        messenger.setMockMethodCallHandler(channel, null);
      });
      final h = await pumpTvMainScreen(tester, otherProfiles: [kid], chosenAtStart: other ? kid : null);
      await settle(h);
      expect(shelfLookups(h), opens);
      await finish(h);
    });
  }

  testWidgets('a shelf link opens at once when nothing is asked', (tester) async {
    final h = await pumpTvMainScreen(tester, otherProfiles: [kid]);
    SystemShelfService().onShelfItemTap!(const ShelfDeepLink('pleya_shelf_1'));
    await settle(h);
    expect(shelfLookups(h), 1);
    await finish(h);
  });
}
