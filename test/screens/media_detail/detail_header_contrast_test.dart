import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/providers/download_provider.dart';
import 'package:pleya/screens/media_detail/detail_header_content_clip.dart';
import 'package:pleya/screens/media_detail/detail_header_light_scrim.dart';
import 'package:pleya/screens/media_detail/mobile/mobile_poster_hero.dart';
import 'package:pleya/screens/media_detail_screen.dart';
import 'package:pleya/services/download_manager_service.dart';
import 'package:pleya/services/download_storage_service.dart';
import 'package:pleya/services/jellyfin_api_cache.dart';
import 'package:pleya/services/plex_api_cache.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/theme/mono_tokens.dart';
import 'package:pleya/utils/detail_header_layout.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:provider/provider.dart';

import '../../test_helpers/golden.dart';
import '../../test_helpers/notice_layer.dart';
import '../../test_helpers/prefs.dart';
import '../../test_helpers/profile_navigation.dart';

/// The title and the facts under it on the tablet and desktop detail header,
/// against the scrim as it is really painted.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadAppFontsForGoldens);

  setUp(() async {
    resetNotices();
    resetSharedPreferencesForTest();
    SettingsService.resetForTesting();
    await SettingsService.getInstance();
    TvDetectionService.debugSetAppleTVOverride(false);
    LocaleSettings.setLocaleSync(AppLocale.en);
  });
  tearDown(() {
    resetNotices();
    TvDetectionService.debugSetAppleTVOverride(null);
  });

  const title = 'A film title without a logo';
  final film = MediaItem(
    id: 'film',
    backend: MediaBackend.jellyfin,
    kind: MediaKind.movie,
    title: title,
    year: 2010,
    rating: 7.6,
    genres: const ['Fantasy'],
  );

  double ratio(Color a, Color b) {
    final la = a.computeLuminance(), lb = b.computeLuminance();
    return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
  }

  Future<void> pumpPage(
    WidgetTester tester, {
    required bool dark,
    required Color picture,
    required Size size,
    required TargetPlatform platform,
    MediaItem? item,
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    PlexApiCache.initialize(db);
    JellyfinApiCache.initialize(db);
    final downloadManager = DownloadManagerService(
      database: db,
      storageService: DownloadStorageService.instance,
      clientResolver: (serverId, {clientScopeId}) => null,
    )..recoveryFuture = Future<void>.value();
    final downloads = DownloadProvider.forTesting(downloadManager: downloadManager, database: db);
    await downloads.ensureInitialized();
    addTearDown(() async {
      downloads.dispose();
      downloadManager.dispose();
      await db.close();
    });
    final theme = monoTheme(dark: dark).copyWith(platform: platform);
    await tester.pumpWidget(
      TranslationProvider(
        child: ChangeNotifierProvider<DownloadProvider>.value(
          value: downloads,
          child: RepaintBoundary(
            key: const ValueKey('shot'),
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              builder: withNoticeLayer(),
              // A title without artwork paints this where the picture goes.
              theme: theme.copyWith(colorScheme: theme.colorScheme.copyWith(surfaceContainerHighest: picture)),
              home: Builder(
                builder: (context) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
                  child: withProfileNavigationScope(child: MediaDetailScreen(metadata: item ?? film)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(MobilePosterHero), findsNothing);
  }

  Future<void> unpump(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  Future<Uint8List> pixels(WidgetTester tester) async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
    return (await tester.runAsync(() async {
      final image = await boundary.toImage();
      try {
        return (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
      } finally {
        image.dispose();
      }
    }))!;
  }

  /// The lowest contrast per piece of text over [picture], the painted ground
  /// for every row of the header.
  Future<(Map<String, double>, List<Color>)> measure(
    WidgetTester tester, {
    required bool dark,
    required Color picture,
    required Size size,
    required TargetPlatform platform,
    required double header,
  }) async {
    await pumpPage(tester, dark: dark, picture: picture, size: size, platform: platform);
    final bytes = await pixels(tester);
    // The scrim is even across the width; x = 8 is left of all ink.
    final grounds = [
      for (var y = 0; y < header; y++)
        Color.fromARGB(
          255,
          bytes[(y * size.width.toInt() + 8) * 4],
          bytes[(y * size.width.toInt() + 8) * 4 + 1],
          bytes[(y * size.width.toInt() + 8) * 4 + 2],
        ),
    ];
    double text(String value) {
      final finder = find.text(value).first;
      final rect = tester.getRect(finder);
      final ink = tester.widget<Text>(finder).style!.color!;
      var worst = double.infinity;
      for (var y = rect.top.ceil(); y < rect.bottom.floor(); y++) {
        worst = math.min(worst, ratio(Color.alphaBlend(ink, grounds[y]), grounds[y]));
      }
      return worst;
    }

    final low = {'title': text(title), 'match': text('76% match'), 'year': text('2010'), 'genre': text('Fantasy')};
    await unpump(tester);
    return (low, grounds);
  }

  for (final (name, size, platform) in [
    ('iPad upright', const Size(834, 1194), TargetPlatform.iOS),
    ('iPad sideways', const Size(1194, 834), TargetPlatform.iOS),
    ('Android tablet', const Size(800, 1280), TargetPlatform.android),
    ('desktop', const Size(1440, 900), TargetPlatform.macOS),
    ('small window', const Size(900, 600), TargetPlatform.windows),
  ]) {
    final header = platform == TargetPlatform.iOS || platform == TargetPlatform.android
        ? tabletDetailHeaderHeight(size.width, size.height)
        : desktopDetailHeaderHeight(size.width, size.height);

    for (final (picture, color) in [('dark', const Color(0xFF101010)), ('white', const Color(0xFFFFFFFF))]) {
      testWidgets('Light, $name: the text reads over a $picture picture', (tester) async {
        final (low, _) = await measure(
          tester,
          dark: false,
          picture: color,
          size: size,
          platform: platform,
          header: header,
        );
        for (final MapEntry(:key, :value) in low.entries) {
          expect(value, greaterThanOrEqualTo(4.5), reason: key);
        }
      });
    }

    // App 16 (V30) asked for Dark's scrim to start behind the whole title. Here
    // it already does, so nothing moved: this holds it there. How dense it
    // should be behind the title on a white picture is not drawn.
    testWidgets('Dark, $name: the scrim starts above the title', (tester) async {
      await pumpPage(tester, dark: true, picture: Colors.white, size: size, platform: platform);
      final top = tester.getRect(find.text(title).first).top;
      expect(top / header, greaterThanOrEqualTo(detailHeaderScrimStops.first));
      await unpump(tester);
    });

    // Michel's rule for Light (VIS-0925-E): never denser than the text's floor
    // or than Dark, whichever is more. Dark itself stays where it was.
    testWidgets('$name: how dense the scrim is', (tester) async {
      double darkScrim(double share) =>
          share < 0.3 ? 0 : (share < 0.8 ? 0.9 * (share - 0.3) / 0.5 : 0.9 + 0.1 * (share - 0.8) / 0.2);

      final (_, dark) = await measure(
        tester,
        dark: true,
        picture: Colors.white,
        size: size,
        platform: platform,
        header: header,
      );
      final (_, light) = await measure(
        tester,
        dark: false,
        picture: Colors.black,
        size: size,
        platform: platform,
        header: header,
      );
      final darkBg = monoTheme(dark: true).extension<MonoTokens>()!.bg;
      final lightBg = monoTheme(dark: false).extension<MonoTokens>()!.bg;
      // What Dark's gradient paints over white, colour by colour: it runs in
      // from transparent black.
      Color paintedDark(double share) => Color.alphaBlend(
        share < 0.8
            ? Color.lerp(Colors.transparent, darkBg.withValues(alpha: 0.9), math.max(0, (share - 0.3) / 0.5))!
            : darkBg.withValues(alpha: 0.9 + 0.1 * (share - 0.8) / 0.2),
        Colors.white,
      );
      // Below the bar behind the back button, which has a fade of its own.
      for (var y = 58; y < header - 1; y++) {
        final share = (y + 0.5) / header;
        final scrim = darkScrim(share);
        expect(dark[y].g, closeTo(paintedDark(share).g, 2.5 / 255), reason: 'Dark, row $y');
        expect(light[y].g / lightBg.g, lessThanOrEqualTo(math.max(0.54, scrim) + 0.01), reason: 'Light, row $y');
        expect(light[y].g / lightBg.g, greaterThanOrEqualTo(scrim - 0.01), reason: 'Light, row $y');
      }
    });
  }

  // DETAIL-LABELS1.
  final header = find.byWidgetPredicate((w) => w is ClipRect && w.clipper is DetailHeaderContentClip);
  Finder inHeader(String text) => find.descendant(of: header, matching: find.text(text));
  final labelled = MediaItem(
    id: 'film',
    backend: MediaBackend.jellyfin,
    kind: MediaKind.movie,
    title: title,
    year: 2010,
    rating: 7.6,
    contentRating: '12',
    durationMs: 5400000,
    genres: const ['Fantasy', 'Adventure', 'Family', 'Animation', 'Comedy', 'Music', 'Mystery', 'Romance'],
  );

  for (final (name, size, platform, labels) in [
    ('iPad upright', const Size(834, 1194), TargetPlatform.iOS, ['2010', '12', 'Fantasy']),
    ('Android tablet', const Size(800, 1280), TargetPlatform.android, ['2010', '12', 'Fantasy']),
    ('desktop', const Size(1440, 900), TargetPlatform.macOS, ['2010', '12', 'Fantasy']),
    // Room for a single row of facts.
    ('low window', const Size(900, 320), TargetPlatform.windows, ['2010', '12']),
  ]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('$name, text at $scale: every label on show is whole', (tester) async {
        await pumpPage(
          tester,
          dark: true,
          picture: Colors.white,
          size: size,
          platform: platform,
          item: labelled,
          textScale: scale,
        );
        for (final label in labels) {
          expect(inHeader(label), findsOneWidget, reason: label);
        }
        var whole = 0;
        for (final label in ['2010', '12', ...labelled.genres!]) {
          final text = inHeader(label);
          if (text.evaluate().isEmpty) continue;
          final box = tester.getRect(find.ancestor(of: text, matching: find.byType(Container)).first);
          final row = tester.getRect(find.ancestor(of: text, matching: find.byType(ClipRect)).first);
          // A row that does not fit is left out whole, never cut through.
          if (box.top >= row.bottom) continue;
          whole++;
          expect(box.top, greaterThanOrEqualTo(row.top - 0.01), reason: label);
          expect(box.bottom, lessThanOrEqualTo(row.bottom + 0.01), reason: label);
        }
        expect(whole, greaterThanOrEqualTo(labels.length));
        expect(tester.takeException(), isNull);
        await unpump(tester);
      });
    }
  }

  testWidgets('A second row of facts is whole too', (tester) async {
    await pumpPage(
      tester,
      dark: true,
      picture: Colors.white,
      size: const Size(620, 900),
      platform: TargetPlatform.macOS,
      item: labelled,
      textScale: 2,
    );
    final first = tester.getRect(find.ancestor(of: inHeader('2010'), matching: find.byType(Container)).first);
    final row = tester.getRect(find.ancestor(of: inHeader('2010'), matching: find.byType(ClipRect)).first);
    final second = tester.getRect(
      find.ancestor(of: inHeader(t.mediaMenu.rate), matching: find.byType(Container)).first,
    );
    expect(second.top, greaterThan(first.bottom));
    expect(second.bottom, lessThanOrEqualTo(row.bottom + 0.01));
    await unpump(tester);
  });

  for (final dark in [true, false]) {
    testWidgets('${dark ? 'Dark' : 'Light'}: the shadow behind the title', (tester) async {
      await pumpPage(
        tester,
        dark: dark,
        picture: Colors.white,
        size: const Size(1440, 900),
        platform: TargetPlatform.macOS,
      );
      // The app bar carries the title as well.
      final [shadow] = tester.widget<Text>(inHeader(title)).style!.shadows!;
      expect(shadow.blurRadius, 8);
      expect(shadow.color, (dark ? Colors.black : Colors.white).withValues(alpha: dark ? 0.5 : 0.55));
      await unpump(tester);
    });
  }

  testWidgets('A low window does not cut the shadow off above the title', (tester) async {
    const size = Size(900, 380);
    await pumpPage(tester, dark: true, picture: Colors.white, size: size, platform: TargetPlatform.windows);
    final block = tester.getRect(header);
    final name = tester.getRect(inHeader(title));
    final bytes = await pixels(tester);
    final y = block.top.floor() - 1;
    int green(int x) => bytes[(y * size.width.toInt() + x) * 4 + 1];
    // Right of the back button, which is dark as well.
    final darkest = [for (var x = 80; x < name.right; x++) green(x)].reduce(math.min);
    expect(darkest, lessThan(green(size.width.toInt() - 8) - 2));
    await unpump(tester);
  });
}
