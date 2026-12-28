import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/unified/canonical_media_identity.dart';
import 'package:pleya/media/unified/unified_media_group.dart';
import 'package:pleya/media/unified/unified_media_source.dart';
import 'package:pleya/media/unified/unified_watch_state.dart';
import 'package:pleya/providers/multi_server_provider.dart';
import 'package:pleya/services/data_aggregation_service.dart';
import 'package:pleya/services/multi_server_manager.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/theme/mono_tokens.dart';
import 'package:pleya/widgets/mobile/mobile_hero_card.dart';
import 'package:pleya/widgets/tv/tv_hero_billboard_controls.dart';
import 'package:provider/provider.dart';

import '../../test_helpers/golden.dart';
import '../../test_helpers/prefs.dart';

/// The ink on the mobile hero against the scrim as it is really painted, over
/// the darkest and the lightest picture a film can bring. In Dark only over a
/// dark one: its scrim starts no lower than the title (App 16), but how dense
/// it should be there on a white picture is not drawn.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadAppFontsForGoldens);

  setUp(() async {
    resetSharedPreferencesForTest();
    SettingsService.resetForTesting();
    await SettingsService.getInstance();
  });

  const summary =
      'A long summary that runs on for two full lines, so the text column takes all the height it can get here.';

  UnifiedMediaGroup group(String id) {
    final source = UnifiedMediaSource.fromItem(
      MediaItem(
        id: id,
        backend: .plex,
        kind: MediaKind.movie,
        title: 'A title that is long enough to need its second line',
        year: 2010,
        summary: summary,
        serverId: 'nas',
        serverName: 'NAS',
      ),
    );
    return UnifiedMediaGroup(
      groupId: id,
      identity: CanonicalMediaIdentity.movie(title: id, year: null),
      sources: [source],
      representativeSourceKey: source.sourceKey,
      watchState: UnifiedWatchState(representativeSourceKey: source.sourceKey, isWatched: true),
    );
  }

  /// Where the title of the card last measured begins, from the card's top.
  late double titleTop;

  double ratio(Color a, Color b) {
    final la = a.computeLuminance(), lb = b.computeLuminance();
    return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
  }

  /// The lowest contrast per piece of ink over [picture], and the painted ground
  /// for every row of the card.
  Future<(Map<String, double>, List<Color>)> measure(
    WidgetTester tester, {
    required ThemeData theme,
    required Color picture,
    required Size card,
  }) async {
    tester.view.physicalSize = Size(card.width, card.height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final manager = MultiServerManager();
    final provider = MultiServerProvider(manager, DataAggregationService(manager));
    addTearDown(provider.dispose);
    // A title without artwork paints `surfaceElevated` where the picture goes.
    final tk = theme.extension<MonoTokens>()!.copyWith(surfaceElevated: picture);
    await tester.pumpWidget(
      ChangeNotifierProvider<MultiServerProvider>.value(
        value: provider,
        child: MaterialApp(
          theme: theme.copyWith(extensions: [tk]),
          home: RepaintBoundary(
            key: const ValueKey('shot'),
            child: MobileHeroCard(
              groups: [group('a'), group('b')],
              width: card.width,
              height: card.height,
              onPlay: (_) {},
              onSecondaryAction: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
    final bytes = (await tester.runAsync(() async {
      final image = await boundary.toImage();
      try {
        return (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
      } finally {
        image.dispose();
      }
    }))!;
    // The scrim is even across the width; x = 8 is left of all ink.
    Color groundAt(int y) {
      final i = (y * card.width.toInt() + 8) * 4;
      return Color.fromARGB(255, bytes[i], bytes[i + 1], bytes[i + 2]);
    }

    double lowest(Rect rect, Color ink) {
      var worst = double.infinity;
      for (var y = rect.top.ceil(); y < rect.bottom.floor(); y++) {
        final ground = groundAt(y);
        worst = math.min(worst, ratio(Color.alphaBlend(ink, ground), ground));
      }
      return worst;
    }

    double text(Finder finder) => lowest(tester.getRect(finder), tester.widget<Text>(finder).style!.color!);

    final details = find.byType(OutlinedButton);
    final segments = find.descendant(of: find.byType(TvHeroSegmentIndicator), matching: find.byType(DecoratedBox));
    final result = {
      'title': text(find.textContaining('A title that')),
      'meta': text(find.textContaining('2010')),
      'watched': text(find.textContaining('\u2713')),
      'summary': text(find.text(summary)),
      'details': text(find.descendant(of: details, matching: find.byType(Text))),
      'details icon': lowest(
        tester.getRect(details),
        tester.widget<Icon>(find.descendant(of: details, matching: find.byType(Icon))).color!,
      ),
      'details outline': lowest(
        tester.getRect(details),
        tester.widget<OutlinedButton>(details).style!.side!.resolve(const {})!.color,
      ),
      'active segment': lowest(
        tester.getRect(segments.first),
        (tester.widget<DecoratedBox>(segments.first).decoration as BoxDecoration).color!,
      ),
    };
    final grounds = [for (var y = 0; y < card.height; y++) groundAt(y)];
    titleTop = tester.getRect(find.textContaining('A title that')).top;
    await tester.pumpWidget(const SizedBox());
    return (result, grounds);
  }

  const cards = [Size(361, 329), Size(343, 260), Size(802, 420)];

  for (final card in cards) {
    for (final (name, picture) in [('dark', const Color(0xFF101010)), ('white', const Color(0xFFFFFFFF))]) {
      testWidgets('Light, ${card.width.toInt()} wide: all ink reads over a $name picture', (tester) async {
        final (low, _) = await measure(tester, theme: monoTheme(dark: false), picture: picture, card: card);
        for (final MapEntry(:key, :value) in low.entries) {
          expect(value, greaterThanOrEqualTo(key == 'details outline' ? 3 : 4.5), reason: key);
        }
      });
    }

    testWidgets('Dark, ${card.width.toInt()} wide: all ink reads over a dark picture', (tester) async {
      for (final oled in [false, true]) {
        final (low, _) = await measure(
          tester,
          theme: monoTheme(dark: true, oled: oled),
          picture: const Color(0xFF101010),
          card: card,
        );
        for (final MapEntry(:key, :value) in low.entries) {
          expect(value, greaterThanOrEqualTo(key == 'details outline' ? 3 : 4.5), reason: key);
        }
      }
    });

    // The dark scrim itself, and Michel's rule for Light (VIS-0925-E): never
    // denser than the text's floor or than Dark, whichever is more.
    testWidgets('${card.width.toInt()} wide: how dense the scrim is', (tester) async {
      // The ramp Light is held to: Dark's as it is drawn, from 0.4.
      double darkScrim(double y) => math.max(0, 0.88 * (y / card.height - 0.4) / 0.6);

      final (_, dark) = await measure(tester, theme: monoTheme(dark: true), picture: Colors.white, card: card);
      // Dark starts there, or at the top of the title where that is higher
      // (App 16). Its foot and its density there stay.
      final start = math.min(0.4, titleTop / card.height);
      final (_, light) = await measure(tester, theme: monoTheme(dark: false), picture: Colors.black, card: card);
      final darkBg = monoTheme(dark: true).extension<MonoTokens>()!.bg,
          lightBg = monoTheme(dark: false).extension<MonoTokens>()!.bg;
      // What the dark gradient paints over white, colour by colour: it runs in
      // from transparent black, so halfway it is darker than its own ground.
      Color paintedDark(double y) => Color.alphaBlend(
        Color.lerp(
          Colors.transparent,
          darkBg.withValues(alpha: 0.88),
          math.max(0, (y / card.height - start) / (1 - start)),
        )!,
        Colors.white,
      );
      // Off the rounded corners. Rounding costs one step of 255 at most.
      for (var y = 15; y < card.height - 15; y++) {
        expect(dark[y].g, closeTo(paintedDark(y + 0.5).g, 1.5 / 255), reason: 'Dark, row $y');
        expect(
          light[y].g / lightBg.g,
          lessThanOrEqualTo(math.max(0.54, darkScrim(y + 0.5)) + 0.01),
          reason: 'Light, row $y',
        );
      }
    });

    // App 16 (V30): on a white picture the dark scrim has begun where the
    // title begins, so the whole title has it behind it. It is nowhere lighter
    // than the scrim that started at 0.4.
    testWidgets('Dark, ${card.width.toInt()} wide: the scrim starts no lower than the title', (tester) async {
      for (final oled in [false, true]) {
        final (_, dark) = await measure(
          tester,
          theme: monoTheme(dark: true, oled: oled),
          picture: Colors.white,
          card: card,
        );
        final bg = monoTheme(dark: true, oled: oled).extension<MonoTokens>()!.bg;
        // A title above 0.4 moves the start up to itself: the picture above it
        // is untouched. A few rows into any title the scrim shows.
        if (titleTop > 16 && titleTop < 0.4 * card.height) {
          expect(dark[titleTop.floor() - 1].g, closeTo(1, 1.5 / 255), reason: 'above the title');
        }
        expect(dark[titleTop.ceil() + 8].g, lessThan(252 / 255), reason: 'eight rows into the title');
        for (var y = 15; y < card.height - 15; y++) {
          final was = Color.alphaBlend(
            Color.lerp(
              Colors.transparent,
              bg.withValues(alpha: 0.88),
              math.max(0, ((y + 0.5) / card.height - 0.4) / 0.6),
            )!,
            Colors.white,
          );
          expect(dark[y].g, lessThanOrEqualTo(was.g + 1.5 / 255), reason: 'row $y');
        }
      }
    });
  }
}
