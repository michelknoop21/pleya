import 'dart:convert';

import 'package:cached_network_image_ce/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/services/hero_focus_points.dart';
import 'package:pleya/media/external_rating.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/screens/media_detail/mobile/detail_ambient_background.dart';
import 'package:pleya/screens/media_detail/mobile/detail_score_row.dart';
import 'package:pleya/screens/media_detail/mobile/detail_dark_style.dart';
import 'package:pleya/screens/media_detail/mobile/mobile_poster_hero.dart';
import 'package:pleya/screens/media_detail/mobile_detail_hero.dart';
import 'package:pleya/theme/mono_theme.dart';

// A 1x1 transparent PNG, so the test never touches the network.
final _onePixelPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

void main() {
  testWidgets('score row renders one icon per rating and no tap target', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: DetailScoreRow(
          ratings: [
            ExternalRating(source: ExternalRatingSource.imdb, value: 7.4),
            ExternalRating(source: ExternalRatingSource.rottenTomatoesCritic, value: 92),
          ],
        ),
      ),
    );
    expect(find.byType(SvgPicture), findsNWidgets(2));
    expect(find.text('7.4'), findsOneWidget);
    expect(find.text('92%'), findsOneWidget);
    expect(find.byType(InkWell), findsNothing);
    expect(find.byType(GestureDetector), findsNothing);
  });

  testWidgets('score row is empty without ratings', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: DetailScoreRow(ratings: [])));
    expect(find.byType(SvgPicture), findsNothing);
    expect(find.byType(Text), findsNothing);
  });

  // Plex's layout: textless art over the full width from the very top, the
  // app draws the title (logo or text) over its bottom.
  test('hero art prefers square art, then the backdrop, never the poster', () {
    MediaItem item({String? square, String? art}) => MediaItem(
      id: 'm',
      backend: MediaBackend.plex,
      kind: MediaKind.movie,
      title: 'Puss in Boots',
      thumbPath: '/poster',
      artPath: art,
      backgroundSquarePath: square,
    );
    expect(MobilePosterHero.textlessArtPath(item(square: '/square', art: '/art')), '/square');
    expect(MobilePosterHero.textlessArtPath(item(art: '/art')), '/art');
    expect(MobilePosterHero.textlessArtPath(item()), isNull);
  });

  group('textless art hero', () {
    final item = MediaItem(
      id: 'm',
      backend: MediaBackend.plex,
      kind: MediaKind.movie,
      title: 'Puss in Boots',
      year: 2011,
      serverId: 's',
      serverName: 'S',
    );

    Future<void> pumpArt(WidgetTester tester, {String? logoUrl, String? posterUrl, ThemeData? theme}) async {
      tester.view.physicalSize = const Size(402, 874);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 62);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: MobilePosterHero(
                item: item,
                artUrl: 'https://x/square.jpg',
                posterUrl: posterUrl,
                logoUrl: logoUrl,
                scoreRow: const SizedBox(),
              ),
            ),
          ),
        ),
      );
    }

    Finder logo() => find.byWidgetPredicate((w) => w is Image && w.semanticLabel == 'Puss in Boots');

    Future<Finder> pumpFocus(WidgetTester tester, HeroFocusPoints points) async {
      tester.view.physicalSize = const Size(402, 874);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: MobilePosterHero(
                item: item,
                artUrl: 'https://x/backdrop.jpg?X-Plex-Token=secret',
                posterUrl: null,
                logoUrl: null,
                scoreRow: const SizedBox(),
                focusPoints: points,
              ),
            ),
          ),
        ),
      );
      return find.byWidgetPredicate(
        (w) => w is CachedNetworkImage && w.imageUrl == 'https://x/backdrop.jpg?X-Plex-Token=secret',
      );
    }

    testWidgets(
      'a wide backdrop slides to its subject on iOS, the way the Home hero does',
      (tester) async {
        const focus = HeroFocus(0.85, 16 / 9);
        final looked = <String>[];
        final points = HeroFocusPoints(
          detect: (path) async => focus,
          localFile: (url, key) async {
            looked.add(key);
            return '/cache/$key';
          },
          readStore: () async => null,
          writeStore: (json) async {},
        );
        final art = await pumpFocus(tester, points);
        CachedNetworkImage image() => tester.widget<CachedNetworkImage>(art);
        expect(image().alignment, Alignment.topCenter, reason: 'the plain crop paints first');
        await tester.pumpAndSettle();
        expect(image().alignment, heroFocusAlignment(focus, boxAspect: 402 / 520));
        expect(image().alignment.x, greaterThan(0.5), reason: 'towards the subject on the right');
        // One file on disk: the lookup reads exactly the entry the image wrote.
        expect(image().cacheKey, looked.single);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      'other phones keep the plain crop and never fetch the backdrop for Vision',
      (tester) async {
        final looked = <String>[];
        final points = HeroFocusPoints(
          detect: (path) async => const HeroFocus(0.85, 16 / 9),
          localFile: (url, key) async {
            looked.add(key);
            return '/cache/$key';
          },
          readStore: () async => null,
          writeStore: (json) async {},
        );
        final art = await pumpFocus(tester, points);
        await tester.pumpAndSettle();
        expect(tester.widget<CachedNetworkImage>(art).alignment, Alignment.topCenter);
        expect(looked, isEmpty);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    testWidgets('art runs full-bleed from the top, under the status bar and the buttons', (tester) async {
      await pumpArt(tester, posterUrl: 'https://x/poster.jpg');
      expect(tester.getSize(find.byType(MobilePosterHero)).height, 640);
      expect(tester.getTopLeft(find.byType(ShaderMask)).dy, 0);
      expect(tester.getSize(find.byType(ShaderMask)).width, 402);
      expect(
        find.byWidgetPredicate((w) => w is CachedNetworkImage && w.imageUrl == 'https://x/poster.jpg'),
        findsNothing,
        reason: 'textless art wins over the poster',
      );
      expect(find.text('2011'), findsOneWidget);
    });

    testWidgets('clear logo over the art, centred, at most 85% wide, named for VoiceOver', (tester) async {
      await pumpArt(tester, logoUrl: 'https://x/logo.png');
      expect(logo(), findsOneWidget);
      expect(find.text('Puss in Boots'), findsNothing);
      final rect = tester.getRect(logo());
      expect(rect.width, lessThanOrEqualTo(402 * 0.85 + 0.01));
      expect(rect.center.dx, moreOrLessEquals(201));
      expect(rect.bottom, lessThan(tester.getTopLeft(find.text('2011')).dy));
    });

    testWidgets('without a logo the title is bold text', (tester) async {
      await pumpArt(tester);
      expect(logo(), findsNothing);
      final title = tester.widget<Text>(find.text('Puss in Boots'));
      expect(title.style?.fontWeight, FontWeight.bold);
    });

    testWidgets('light app theme: the page theme keeps the title white, no plate behind it', (tester) async {
      await pumpArt(tester, theme: mobileDetailTheme(monoTheme(dark: false)));
      expect(tester.widget<Text>(find.text('Puss in Boots')).style?.color, Colors.white);
      expect(find.byType(BackdropFilter), findsNothing);
    });
  });

  testWidgets('without any art the title is text under the back/more bar', (tester) async {
    final item = MediaItem(
      id: 'm',
      backend: MediaBackend.jellyfin,
      kind: MediaKind.movie,
      title: 'Sintel',
      serverId: 's',
      serverName: 'S',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MobilePosterHero(item: item, artUrl: null, posterUrl: null, logoUrl: null, scoreRow: const SizedBox()),
        ),
      ),
    );
    expect(find.text('Sintel'), findsOneWidget);
    expect(find.byType(ShaderMask), findsNothing);
  });

  testWidgets('poster-only: 640 high at 402 wide, poster runs from the very top, no logo or title over it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402, 900);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 62);
    addTearDown(tester.view.reset);
    final item = MediaItem(
      id: 'm',
      backend: MediaBackend.jellyfin,
      kind: MediaKind.movie,
      title: 'Sintel',
      year: 2010,
      genres: const ['Animation', 'Fantasy'],
      contentRating: '12',
      serverId: 's',
      serverName: 'S',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: MobilePosterHero(
              item: item,
              artUrl: null,
              posterUrl: 'https://x/poster.jpg',
              logoUrl: 'https://x/logo.png',
              scoreRow: const SizedBox(),
            ),
          ),
        ),
      ),
    );
    // The hero keeps its 640 so the actions stay on the first screen; since
    // variant B the poster fills the screen from the top edge, under the
    // status bar and the back/more buttons.
    expect(tester.getSize(find.byType(MobilePosterHero)).height, 640);
    expect(tester.getTopLeft(find.byType(ShaderMask)).dy, 0);
    expect(tester.getSize(find.byType(ShaderMask)).height, 640);
    expect(tester.widget<ShaderMask>(find.byType(ShaderMask)).blendMode, BlendMode.dstIn);
    expect(find.text('2010'), findsOneWidget);
    expect(find.text('Animation, Fantasy'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    // The poster carries the title; no logo and no second headline over it.
    expect(find.text('Sintel'), findsNothing);
    expect(find.byWidgetPredicate((w) => w is Image && w.semanticLabel == 'Sintel'), findsNothing);
  });

  testWidgets('ambient background blurs once and sits behind the child', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: DetailAmbientBackground(
          image: MemoryImage(_onePixelPng),
          child: const SizedBox(height: 100, child: Text('page')),
        ),
      ),
    );
    expect(find.byType(ImageFiltered), findsOneWidget);
    expect(find.text('page'), findsOneWidget);

    await tester.pumpWidget(const MaterialApp(home: DetailAmbientBackground(image: null, child: Text('page'))));
    expect(find.byType(ImageFiltered), findsNothing);
  });

  testWidgets('on a short page the glow runs on past the content, not cut at its height', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Align(
          alignment: Alignment.topCenter,
          child: DetailAmbientBackground(
            image: MemoryImage(_onePixelPng),
            child: const SizedBox(height: 300, width: 390, child: Text('page')),
          ),
        ),
      ),
    );
    final outer = find.descendant(of: find.byType(DetailAmbientBackground), matching: find.byType(Stack)).first;
    expect(tester.widget<Stack>(outer).clipBehavior, Clip.none);
    expect(tester.getSize(outer).height, 300);
    final glow = find.descendant(of: outer, matching: find.byType(RepaintBoundary)).first;
    expect(tester.getSize(glow).height, 1500, reason: 'the glow keeps its full height below a 300 pt page');
  });

  // Light theme: the poster fades into a near-white page, so the meta line,
  // the rating frame and the score labels over the fade must be dark ink.
  group('hero foreground is white on the dark page', () {
    final item = MediaItem(
      id: 'm',
      backend: MediaBackend.jellyfin,
      kind: MediaKind.movie,
      title: 'Sintel',
      year: 2010,
      contentRating: '12',
      serverId: 's',
      serverName: 'S',
    );

    Future<({Color? meta, Color? rating, Color? score})> pumpPoster(WidgetTester tester, ThemeData theme) async {
      tester.view.physicalSize = const Size(402, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Color? score;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: MobilePosterHero(
                item: item,
                artUrl: null,
                posterUrl: 'https://x/poster.jpg',
                logoUrl: null,
                scoreRow: Builder(
                  builder: (context) {
                    score = DefaultTextStyle.of(context).style.color;
                    return const SizedBox();
                  },
                ),
              ),
            ),
          ),
        ),
      );
      return (
        meta: tester.widget<Text>(find.text('2010')).style?.color,
        rating: tester.widget<Text>(find.text('12')).style?.color,
        score: score,
      );
    }

    testWidgets('light app theme: the page theme keeps meta, rating and scores white', (tester) async {
      final c = await pumpPoster(tester, mobileDetailTheme(monoTheme(dark: false)));
      expect(c.meta, Colors.white);
      expect(c.rating, Colors.white);
      expect(c.score, Colors.white);
    });

    for (final oled in [false, true]) {
      testWidgets('dark theme (oled: $oled): meta, rating and scores stay white', (tester) async {
        final c = await pumpPoster(tester, monoTheme(dark: true, oled: oled));
        expect(c.meta, Colors.white);
        expect(c.rating, Colors.white);
        expect(c.score, Colors.white);
      });
    }

    Future<Color?> glyphOf(WidgetTester tester, ThemeData theme) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: GlassCircleButton(icon: Icons.arrow_back_rounded, onPressed: () {}, tooltip: 'Back'),
          ),
        ),
      );
      // MaterialApp animates a theme change; let it land.
      await tester.pumpAndSettle();
      return tester.widget<Icon>(find.byIcon(Icons.arrow_back_rounded)).color;
    }

    testWidgets('glass circle glyph is dark ink in light theme, white in dark', (tester) async {
      final light = monoTheme(dark: false);
      expect(await glyphOf(tester, light), light.colorScheme.onSurface);
      expect(await glyphOf(tester, monoTheme(dark: true)), Colors.white);
      expect(await glyphOf(tester, monoTheme(dark: true, oled: true)), Colors.white);
    });
  });

  testWidgets('score row names each source for VoiceOver', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      const MaterialApp(
        home: DetailScoreRow(
          ratings: [
            ExternalRating(source: ExternalRatingSource.imdb, value: 7.4),
            ExternalRating(source: ExternalRatingSource.rottenTomatoesCritic, value: 92),
          ],
        ),
      ),
    );
    expect(find.bySemanticsLabel('IMDb 7.4'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Rotten Tomatoes.* 92%$')), findsOneWidget);
    semantics.dispose();
  });

  // M-2: the bar owns the status bar style also before it collapses.
  for (final dark in [false, true]) {
    testWidgets('hero bar sets the status bar style from the theme at rest (dark: $dark)', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: monoTheme(dark: dark),
          home: Scaffold(body: MobileDetailHeroBar(leading: const SizedBox())),
        ),
      );
      final region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
        find.descendant(
          of: find.byType(MobileDetailHeroBar),
          matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
        ),
      );
      expect(region.value, dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark);
    });
  }
}
