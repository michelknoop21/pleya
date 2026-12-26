import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/utils/orientation_helper.dart';
import 'package:pleya/utils/platform_detector.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('restoreSystemUI explicitly shows overlays before edge-to-edge', () async {
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        calls.add(call);
        return null;
      },
    );
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await OrientationHelper.restoreSystemUI();

    expect(calls, hasLength(2));
    expect(calls[0].method, 'SystemChrome.setEnabledSystemUIOverlays');
    expect(calls[0].arguments, ['SystemUiOverlay.top', 'SystemUiOverlay.bottom']);
    expect(calls[1].method, 'SystemChrome.setEnabledSystemUIMode');
    expect(calls[1].arguments, 'SystemUiMode.edgeToEdge');
  });

  // Review #805, I-1: the lock is on the whole activity, so it follows the
  // display on Android while the layout follows the window.
  group('the default orientation', () {
    final android = TargetPlatformVariant.only(TargetPlatform.android);
    const portrait = ['DeviceOrientation.portraitUp', 'DeviceOrientation.portraitDown'];
    const landscape = ['DeviceOrientation.landscapeLeft', 'DeviceOrientation.landscapeRight'];
    const all = [...portrait, ...landscape];
    late List<Object?> asked;

    void setScreen(WidgetTester tester, {required Size display, Size? window, double ratio = 2}) {
      tester.view.devicePixelRatio = ratio;
      tester.view.display.size = display * ratio;
      tester.view.physicalSize = (window ?? display) * ratio;
    }

    /// Asks for the default the way the app does: from a first screen that is
    /// replaced right after, so nothing is left in the tree to ask again.
    Future<BuildContext> launch(WidgetTester tester) async {
      asked = [];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'SystemChrome.setPreferredOrientations') asked.add(call.arguments);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      addTearDown(tester.view.reset);
      addTearDown(tester.view.display.reset);
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(MaterialApp(navigatorKey: navigator, home: const _AsksForDefault()));
      navigator.currentState!.pushReplacement(MaterialPageRoute<void>(builder: (_) => const Text('main')));
      await tester.pumpAndSettle();
      return tester.element(find.text('main'));
    }

    testWidgets('a tablet started in a narrow split window is never locked to portrait', (tester) async {
      setScreen(tester, display: const Size(1280, 800), window: const Size(426, 800));
      final context = await launch(tester);
      expect(PlatformDetector.isPhone(context), isTrue, reason: 'the layout follows the window');
      expect(asked, everyElement(all));
      expect(asked, isNotEmpty);

      setScreen(tester, display: const Size(1280, 800));
      await tester.pumpAndSettle();
      expect(PlatformDetector.isTablet(context), isTrue);
      expect(asked, everyElement(all));
    }, variant: android);

    testWidgets('a phone is locked to portrait, also in half a screen', (tester) async {
      setScreen(tester, display: const Size(412, 915), window: const Size(412, 450), ratio: 2.625);
      await launch(tester);
      expect(asked, everyElement(portrait));
      expect(asked, isNotEmpty);
    }, variant: android);

    testWidgets('a foldable is unlocked when it opens and locked when it closes', (tester) async {
      setScreen(tester, display: const Size(411, 960), ratio: 2.625);
      await launch(tester);
      expect(asked.last, portrait);

      asked.clear();
      setScreen(tester, display: const Size(673, 841), ratio: 2.625);
      await tester.pumpAndSettle();
      expect(asked.last, all, reason: 'open');

      asked.clear();
      setScreen(tester, display: const Size(411, 960), ratio: 2.625);
      await tester.pumpAndSettle();
      expect(asked.last, portrait, reason: 'closed again');
    }, variant: android);

    testWidgets('a rotation asks nothing new', (tester) async {
      setScreen(tester, display: const Size(800, 1280));
      await launch(tester);
      asked.clear();
      setScreen(tester, display: const Size(1280, 800));
      await tester.pumpAndSettle();
      expect(asked, isEmpty);
    }, variant: android);

    for (final (name, takeOver) in <(String, void Function())>[
      ('locked to landscape', OrientationHelper.setLandscapeOrientation),
      ('free to turn', () => OrientationHelper.allowAllOrientations()),
    ]) {
      testWidgets('folding leaves a player $name alone, and closing it asks for the new display', (tester) async {
        setScreen(tester, display: const Size(673, 841), ratio: 2.625);
        await launch(tester);
        takeOver();
        await tester.pump();
        asked.clear();

        setScreen(tester, display: const Size(411, 960), ratio: 2.625);
        await tester.pumpAndSettle();
        expect(asked, isEmpty);

        // The player's cached answer is from before the fold.
        await OrientationHelper.applyDefaultOrientations(isPhone: false);
        expect(asked, [portrait]);
      }, variant: android);
    }

    testWidgets('a device in TV mode is not locked', (tester) async {
      TvDetectionService.debugSetTVOverride(true);
      addTearDown(() => TvDetectionService.debugSetTVOverride(null));
      setScreen(tester, display: const Size(411, 960), ratio: 2.625);
      await launch(tester);
      expect(asked, everyElement(all));
    }, variant: android);

    testWidgets(
      'iOS keeps going by the device, and asks nothing when the screen changes',
      (tester) async {
        TvDetectionService.debugSetIPhoneHardwareOverride(true);
        addTearDown(() => TvDetectionService.debugSetIPhoneHardwareOverride(null));
        // A display past 600, which only Android looks at.
        setScreen(tester, display: const Size(834, 1194), window: const Size(393, 852));
        await launch(tester);
        expect(asked, everyElement(portrait));
        asked.clear();
        setScreen(tester, display: const Size(1194, 834));
        await tester.pumpAndSettle();
        expect(asked, isEmpty);

        TvDetectionService.debugSetIPhoneHardwareOverride(false);
        await launch(tester);
        expect(asked, everyElement(all), reason: 'iPad');
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  });
}

class _AsksForDefault extends StatefulWidget {
  const _AsksForDefault();

  @override
  State<_AsksForDefault> createState() => _AsksForDefaultState();
}

/// The same lifecycle as `OrientationAwareSetup` in `main.dart`.
class _AsksForDefaultState extends State<_AsksForDefault> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    OrientationHelper.restoreDefaultOrientations(context);
  }

  @override
  Widget build(BuildContext context) => const SizedBox();
}
