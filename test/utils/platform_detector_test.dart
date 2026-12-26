import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/utils/platform_detector.dart';

void main() {
  group('isIPad', () {
    tearDown(() {
      TvDetectionService.debugSetAppleTVOverride(null);
      TvDetectionService.debugSetIOSAppOnMacOverride(null);
    });

    Future<bool> isIPad(WidgetTester tester, TargetPlatform platform, Size size, double ratio) async {
      late bool answer;
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(size: size, devicePixelRatio: ratio),
          child: Theme(
            data: ThemeData(platform: platform),
            child: Builder(
              builder: (context) {
                answer = PlatformDetector.isIPad(context);
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      return answer;
    }

    testWidgets('an iPad is one, in either orientation', (tester) async {
      expect(await isIPad(tester, TargetPlatform.iOS, const Size(834, 1194), 2), isTrue);
      expect(await isIPad(tester, TargetPlatform.iOS, const Size(1194, 834), 2), isTrue);
    });

    testWidgets('a narrow iPad window is still an iPad, not a phone', (tester) async {
      expect(await isIPad(tester, TargetPlatform.iOS, const Size(320, 1100), 2), isTrue);
    });

    testWidgets('an iPhone is not', (tester) async {
      expect(await isIPad(tester, TargetPlatform.iOS, const Size(393, 852), 3), isFalse);
    });

    testWidgets('the iOS app on a Mac is not', (tester) async {
      TvDetectionService.debugSetIOSAppOnMacOverride(true);
      expect(await isIPad(tester, TargetPlatform.iOS, const Size(1194, 834), 2), isFalse);
    });

    testWidgets('Apple TV, an Android tablet and a Mac are not', (tester) async {
      expect(await isIPad(tester, TargetPlatform.android, const Size(1194, 834), 2), isFalse);
      expect(await isIPad(tester, TargetPlatform.macOS, const Size(1194, 834), 2), isFalse);
      TvDetectionService.debugSetAppleTVOverride(true);
      expect(await isIPad(tester, TargetPlatform.iOS, const Size(1920, 1080), 2), isFalse);
    });
  });

  // M-1 (review #739): real logical sizes and pixel ratios.
  group('phone or tablet', () {
    tearDown(() {
      TvDetectionService.debugSetIPhoneHardwareOverride(null);
      TvDetectionService.debugSetAppleTVOverride(null);
    });

    Future<({bool phone, bool tablet, bool iPhone, bool iPad})> classify(
      WidgetTester tester,
      Size size,
      double ratio, {
      TargetPlatform platform = TargetPlatform.iOS,
    }) async {
      late ({bool phone, bool tablet, bool iPhone, bool iPad}) answer;
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(size: size, devicePixelRatio: ratio),
          child: Theme(
            data: ThemeData(platform: platform),
            child: Builder(
              builder: (context) {
                answer = (
                  phone: PlatformDetector.isPhone(context),
                  tablet: PlatformDetector.isTablet(context),
                  iPhone: PlatformDetector.isIPhone(context),
                  iPad: PlatformDetector.isIPad(context),
                );
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      return answer;
    }

    const phone = (phone: true, tablet: false, iPhone: true, iPad: false);
    const tablet = (phone: false, tablet: true, iPhone: false, iPad: true);

    for (final (name, size, ratio) in const [
      ('iPhone XR and 11', Size(414, 896), 2.0),
      ('iPhone XR and 11 with Display Zoom', Size(375, 812), 2.0),
      ('iPhone SE', Size(375, 667), 2.0),
      ('iPhone 16', Size(393, 852), 3.0),
      ('iPhone 16 Pro Max', Size(440, 956), 3.0),
    ]) {
      testWidgets('$name is a phone, in either orientation', (tester) async {
        TvDetectionService.debugSetIPhoneHardwareOverride(true);
        expect(await classify(tester, size, ratio), phone);
        expect(await classify(tester, size.flipped, ratio), phone);
      });
    }

    for (final (name, size) in const [
      ('iPad mini', Size(744, 1133)),
      ('iPad 11 inch', Size(834, 1194)),
      ('iPad 13 inch', Size(1032, 1376)),
    ]) {
      testWidgets('$name is a tablet, in either orientation', (tester) async {
        TvDetectionService.debugSetIPhoneHardwareOverride(false);
        expect(await classify(tester, size, 2), tablet);
        expect(await classify(tester, size.flipped, 2), tablet);
      });
    }

    testWidgets('a narrow iPad window stays a tablet, also at the exact size of an iPhone 11', (tester) async {
      TvDetectionService.debugSetIPhoneHardwareOverride(false);
      expect(await classify(tester, const Size(320, 1133), 2), tablet, reason: 'Slide Over');
      expect(await classify(tester, const Size(375, 1194), 2), tablet, reason: 'Split View');
      expect(await classify(tester, const Size(414, 896), 2), tablet, reason: 'a free window');
    });

    group('Android goes by the shortest side', () {
      const android = TargetPlatform.android;
      const androidPhone = (phone: true, tablet: false, iPhone: false, iPad: false);
      const androidTablet = (phone: false, tablet: true, iPhone: false, iPad: false);

      tearDown(() => TvDetectionService.debugSetTVOverride(null));

      for (final (name, size, ratio, expected) in const [
        ('a 720p phone', Size(384, 853), 1.875, androidPhone),
        ('a phone the size of an iPhone 11', Size(414, 896), 2.0, androidPhone),
        ('a Pixel', Size(412, 915), 2.625, androidPhone),
        ('one pixel under the line', Size(599, 1200), 1.0, androidPhone),
        ('exactly on the line', Size(600, 960), 1.0, androidTablet),
        ('a 10 inch tablet', Size(800, 1280), 2.0, androidTablet),
        ('an unfolded foldable', Size(673, 841), 2.625, androidTablet),
        ('the same foldable, folded', Size(411, 960), 2.625, androidPhone),
      ]) {
        testWidgets('$name, in either orientation', (tester) async {
          expect(await classify(tester, size, ratio, platform: android), expected);
          expect(await classify(tester, size.flipped, ratio, platform: android), expected);
        });
      }

      testWidgets('split screen on a 1280x800 tablet: half stays a tablet, a third is a phone', (tester) async {
        expect(await classify(tester, const Size(640, 800), 2, platform: android), androidTablet);
        expect(await classify(tester, const Size(426, 800), 2, platform: android), androidPhone);
      });

      testWidgets('Android TV keeps the diagonal', (tester) async {
        TvDetectionService.debugSetTVOverride(true);
        // Under 600 on the short side, a tablet by diagonal; and the reverse.
        expect((await classify(tester, const Size(960, 540), 2, platform: android)).tablet, isTrue);
        expect((await classify(tester, const Size(640, 600), 4, platform: android)).tablet, isFalse);
      });
    });

    testWidgets('other platforms keep the diagonal', (tester) async {
      for (final platform in TargetPlatform.values.where((p) => p != TargetPlatform.android)) {
        expect(
          (await classify(tester, const Size(414, 896), 2, platform: platform)).tablet,
          isTrue,
          reason: '$platform',
        );
        expect(
          (await classify(tester, const Size(640, 600), 4, platform: platform)).tablet,
          isFalse,
          reason: '$platform',
        );
      }
    });

    testWidgets('desktop and Apple TV are neither phone nor iPad', (tester) async {
      final mac = await classify(tester, const Size(1280, 800), 2, platform: TargetPlatform.macOS);
      expect((mac.phone, mac.iPhone, mac.iPad), (false, false, false));
      TvDetectionService.debugSetAppleTVOverride(true);
      final tv = await classify(tester, const Size(1920, 1080), 2);
      expect((tv.phone, tv.tablet, tv.iPhone, tv.iPad), (false, true, false, false));
    });

    test('the UIKit model decides, and the iOS app on a Mac is never an iPhone', () {
      expect(isIPhoneModel('iPhone', isIOSAppOnMac: false), isTrue);
      expect(isIPhoneModel('iPad', isIOSAppOnMac: false), isFalse);
      expect(isIPhoneModel('iPhone', isIOSAppOnMac: true), isFalse);
    });
  });

  group('detectAndroidTvFromSystemFeatures', () {
    test('detects leanback devices', () {
      final detection = detectAndroidTvFromSystemFeatures([
        'android.software.leanback',
        'android.hardware.touchscreen',
      ]);

      expect(detection.isTv, isTrue);
      expect(detection.reasons, contains('leanback'));
      expect(detection.reasons, isNot(contains('no_touchscreen')));
    });

    test('detects Fire TV even when touchscreen is present', () {
      final detection = detectAndroidTvFromSystemFeatures(['amazon.hardware.fire_tv', 'android.hardware.touchscreen']);

      expect(detection.isTv, isTrue);
      expect(detection.reasons, contains('fire_tv'));
      expect(detection.reasons, isNot(contains('no_touchscreen')));
    });

    test('detects devices without real touchscreen capability', () {
      final detection = detectAndroidTvFromSystemFeatures(['android.hardware.faketouch']);

      expect(detection.isTv, isTrue);
      expect(detection.reasons, contains('no_touchscreen'));
    });

    test('detects television feature', () {
      final detection = detectAndroidTvFromSystemFeatures([
        'android.hardware.type.television',
        'android.hardware.touchscreen',
      ]);

      expect(detection.isTv, isTrue);
      expect(detection.reasons, contains('television_feature'));
    });

    test('does not classify touchscreen-only devices as TV', () {
      final detection = detectAndroidTvFromSystemFeatures(['android.hardware.touchscreen']);

      expect(detection.isTv, isFalse);
      expect(detection.reasons, isEmpty);
    });

    test('does not classify empty feature lists as no-touchscreen TVs', () {
      final detection = detectAndroidTvFromSystemFeatures(const []);

      expect(detection.isTv, isFalse);
      expect(detection.reasons, isEmpty);
    });
  });
}
