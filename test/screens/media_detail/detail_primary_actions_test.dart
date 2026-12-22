import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/screens/media_detail/mobile/detail_dark_style.dart';
import 'package:pleya/screens/media_detail/mobile/detail_primary_actions.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/automation/automation_node.dart';
import 'package:pleya/i18n/strings.g.dart';

import '../../test_helpers/golden.dart';

void main() {
  testWidgets('automation selection matches the action semantic state', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DetailPrimaryActions(
            playLabel: 'Play',
            actions: [
              DetailActionItem(
                key: const Key('media-detail.action.download'),
                icon: Icons.download_done,
                label: 'Download',
                active: true,
                onTap: () {},
              ),
            ],
          ),
        ),
      ),
    );
    final node = tester
        .widgetList<AutomationNode>(find.byType(AutomationNode))
        .singleWhere((node) => node.instance == 'download');
    expect(node.state?.call(), {'selected': true});
  });

  testWidgets('play-from-start only shows while there is progress', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DetailPrimaryActions(playLabel: 'Afspelen', onPlay: () {}, actions: const []),
        ),
      ),
    );
    expect(find.byKey(const Key('media-detail.play-from-start')), findsNothing);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DetailPrimaryActions(
            playLabel: 'Hervatten',
            playDetail: 'nog 8 min',
            onPlay: () {},
            onPlayFromStart: () {},
            actions: const [],
          ),
        ),
      ),
    );
    expect(find.byKey(const Key('media-detail.play-from-start')), findsOneWidget);
  });

  testWidgets('actions share the width equally, every circle is the same dark pill, active is only semantic', (
    tester,
  ) async {
    final tapped = <String>[];
    DetailActionItem item(String id, {bool active = false}) => DetailActionItem(
      key: Key('media-detail.action.$id'),
      icon: Icons.circle,
      label: id,
      active: active,
      semanticLabel: 'spoken $id',
      onTap: () => tapped.add(id),
    );
    tester.view.physicalSize = const Size(600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: monoTheme(dark: true),
        home: Scaffold(
          body: DetailPrimaryActions(
            playLabel: 'Afspelen',
            onPlay: () {},
            actions: [
              item('watchlist'),
              item('trailer'),
              item('watched', active: true),
              item('download'),
              item('more'),
            ],
          ),
        ),
      ),
    );

    final widths = [
      for (final id in ['watchlist', 'trailer', 'watched', 'download', 'more'])
        tester.getSize(find.byKey(Key('media-detail.action.$id'))).width,
    ];
    expect(widths.toSet(), hasLength(1));
    expect(widths.first, moreOrLessEquals(600 / 5));
    expect(tester.takeException(), isNull);

    Color? circleOf(String id) =>
        ((tester
                    .widget<DecoratedBox>(
                      find.descendant(
                        of: find.byKey(Key('media-detail.action.$id')),
                        matching: find.byType(DecoratedBox),
                      ),
                    )
                    .decoration)
                as ShapeDecoration)
            .color;
    // Plex look: no white circle for the active state, the glyph carries it.
    expect(circleOf('watched'), kDetailPillColor);
    expect(circleOf('trailer'), kDetailPillColor);
    final watched = tester.getSemantics(find.byKey(const Key('media-detail.action.watched'))).getSemanticsData();
    expect(watched.flagsCollection.isSelected, ui.Tristate.isTrue);

    expect(find.bySemanticsLabel('spoken watched'), findsOneWidget);
    await tester.tap(find.byKey(const Key('media-detail.action.more')));
    expect(tapped, ['more']);
  });

  group('labels are never cut off (I2)', () {
    setUpAll(loadAppFontsForGoldens);
    tearDown(() => LocaleSettings.setLocale(AppLocale.en));

    Future<void> pumpRow(WidgetTester tester, Size size, {double textScale = 1, String? detail}) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final labels = t.detailActions;
      await tester.pumpWidget(
        MaterialApp(
          // The app leaves this style to the system font; Inter is what the
          // test can measure.
          theme: monoTheme(dark: true).copyWith(textTheme: monoTheme(dark: true).textTheme.apply(fontFamily: 'Inter')),
          home: MediaQuery(
            data: MediaQueryData(size: size, textScaler: TextScaler.linear(textScale)),
            child: Scaffold(
              body: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: DetailPrimaryActions(
                  playLabel: t.common.resume,
                  playDetail: detail ?? '· ${labels.timeLeft(time: '1 u 41 min')}',
                  onPlay: () {},
                  onPlayFromStart: () {},
                  actions: [
                    for (final (id, label) in [
                      ('watchlist', labels.watchlist),
                      ('trailer', labels.trailer),
                      ('watched', labels.watched),
                      ('download', labels.download),
                      ('more', labels.more),
                    ])
                      DetailActionItem(
                        key: Key('media-detail.action.$id'),
                        icon: Icons.circle,
                        label: label,
                        onTap: () {},
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    Iterable<RenderParagraph> paragraphs(WidgetTester tester, Finder of) => tester
        .renderObjectList<RenderParagraph>(find.descendant(of: of, matching: find.byType(RichText)))
        .where((p) => p.text.style?.fontFamily != 'MaterialIcons');

    /// Lines a paragraph takes, and whether it lost anything.
    int linesOf(RenderParagraph p) {
      expect(p.didExceedMaxLines, isFalse, reason: p.text.toPlainText());
      return p
          .getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: p.text.toPlainText().length))
          .map((b) {
            return b.top.round();
          })
          .toSet()
          .length;
    }

    for (final locale in AppLocale.values) {
      testWidgets('${locale.languageCode}: five on one line, on the narrowest iPhone', (tester) async {
        await tester.runAsync(() => LocaleSettings.setLocale(locale));
        await pumpRow(tester, const Size(375, 667));

        final cells = [
          for (final id in ['watchlist', 'trailer', 'watched', 'download', 'more'])
            find.byKey(Key('media-detail.action.$id')),
        ];
        expect({for (final cell in cells) tester.getRect(cell).top}, hasLength(1));
        for (final cell in cells) {
          expect(paragraphs(tester, cell).map(linesOf), everyElement(1));
          expect(tester.getSize(cell).shortestSide, greaterThanOrEqualTo(44));
        }
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('nl: the time left stays on the line, for a film and for an episode', (tester) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.nl));
      for (final detail in ['· nog 1 u 41 min', '· S2 A1 · nog 17 min']) {
        await pumpRow(tester, const Size(375, 667), detail: detail);
        final play = find.byKey(const Key('media-detail.play'));
        expect(find.descendant(of: play, matching: find.text('Hervatten $detail')), findsOneWidget);
        expect(paragraphs(tester, play).map(linesOf), everyElement(1));
        expect(tester.getSize(play).height, 52);
      }
    });

    testWidgets('large text: the row breaks between actions and the button grows', (tester) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.nl));
      await pumpRow(tester, const Size(375, 667), textScale: 2);

      final cells = [
        for (final id in ['watchlist', 'trailer', 'watched', 'download', 'more'])
          find.byKey(Key('media-detail.action.$id')),
      ];
      expect({for (final cell in cells) tester.getRect(cell).top}.length, greaterThan(1));
      expect({for (final cell in cells) tester.getSize(cell).width}, hasLength(1));
      for (final cell in cells) {
        expect(paragraphs(tester, cell).map(linesOf), everyElement(1));
      }
      final play = find.byKey(const Key('media-detail.play'));
      expect(paragraphs(tester, play).map(linesOf), [1, 1]);
      expect(tester.getSize(play).height, greaterThan(52));
      expect(tester.takeException(), isNull);
    });

    testWidgets('large text: the episode and the time left are never broken halfway', (tester) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.nl));
      for (final width in [320.0, 375.0, 393.0]) {
        for (final (detail, lines) in [
          ('· nog 1 u 41 min', ['Hervatten', 'nog 1 u 41 min']),
          ('· S12 A110 · nog 3 u 19 min', ['Hervatten', 'S12 A110', 'nog 3 u 19 min']),
        ]) {
          await pumpRow(tester, Size(width, 667), textScale: 2, detail: detail);
          final play = find.byKey(const Key('media-detail.play'));
          expect([for (final p in paragraphs(tester, play)) p.text.toPlainText()], lines);
          expect(paragraphs(tester, play).map(linesOf), everyElement(1));
          // Inside the capsule, round ends included, also after shrinking.
          final button = RRect.fromRectAndRadius(
            tester.getRect(play),
            Radius.circular(tester.getSize(play).height / 2),
          );
          for (final line in lines) {
            final rect = tester.getRect(find.descendant(of: play, matching: find.text(line)));
            expect(button.contains(rect.topLeft) && button.contains(rect.bottomRight), isTrue, reason: '$width: $line');
          }
          expect(tester.takeException(), isNull);
        }
      }
    });
  });

  // Variant B: the page is always dark, so the play button is solid white
  // with a black label in every theme, and nothing sits on a plate.
  for (final dark in [false, true]) {
    testWidgets('play button is solid white with black ink (dark theme: $dark), no plate', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: monoTheme(dark: dark),
          home: Scaffold(
            body: DetailPrimaryActions(
              playLabel: 'Afspelen',
              onPlay: () {},
              onPlayFromStart: () {},
              actions: [
                DetailActionItem(
                  key: const Key('media-detail.action.watched'),
                  icon: Icons.circle,
                  label: 'watched',
                  active: true,
                  onTap: () {},
                ),
              ],
            ),
          ),
        ),
      );
      final play = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(play.style?.backgroundColor?.resolve({}), Colors.white);
      expect(play.style?.backgroundColor?.resolve({})?.a, 1.0);
      expect(play.style?.foregroundColor?.resolve({}), Colors.black);
      final restart = tester.widget<Material>(find.byKey(const Key('media-detail.play-from-start')));
      expect(restart.color, kDetailPillColor);
      expect(find.byType(BackdropFilter), findsNothing);
    });
  }
}
