import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/media_file_info.dart';
import 'package:pleya/media/media_source_info.dart';
import 'package:pleya/screens/media_detail/mobile/detail_tech_table.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/utils/media_quality_labels.dart';

void main() {
  setUp(() async => LocaleSettings.setLocale(AppLocale.nl));

  testWidgets('single audio track: row without chevron and not tappable', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DetailTechTable(
            videoLabel: '1080p (H.264)',
            audioLabel: 'Engels (AAC stereo)',
            onAudioTap: null,
            subtitleLabel: 'Uit',
            onSubtitleTap: () {},
          ),
        ),
      ),
    );
    expect(find.byIcon(Symbols.chevron_right_rounded), findsOneWidget); // alleen de ondertitelrij
    expect(find.text('Ondertiteling'), findsOneWidget);
    expect(find.ancestor(of: find.text('Engels (AAC stereo)'), matching: find.byType(InkWell)), findsNothing);
  });

  testWidgets('light theme: values take the page text colour, not white', (tester) async {
    final theme = monoTheme(dark: false);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: DetailTechTable(videoLabel: '1080p (H.264)', audioLabel: 'Engels (AAC stereo)', subtitleLabel: 'Uit'),
        ),
      ),
    );
    for (final value in ['1080p (H.264)', 'Engels (AAC stereo)', 'Uit']) {
      expect(tester.widget<Text>(find.text(value)).style?.color, theme.colorScheme.onSurface, reason: value);
    }
    expect(tester.widget<Text>(find.text('Video')).style?.color, isNot(Colors.white.withValues(alpha: 0.7)));
  });

  testWidgets('the source row comes first, opens on a tap and is there before the tracks (I2)', (tester) async {
    var taps = 0;
    final source = DetailTechSource(label: 'NAS · 2 bronnen', server: 'NAS', onTap: () => taps++);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: DetailTechTable(source: source)),
      ),
    );
    await tester.tap(find.text('NAS · 2 bronnen'));
    expect(taps, 1);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DetailTechTable(source: source, videoLabel: '4K', audioLabel: 'Engels', subtitleLabel: 'Uit'),
        ),
      ),
    );
    final tops = [
      for (final name in ['Bron', 'Video', 'Audio', 'Ondertiteling']) tester.getTopLeft(find.text(name)).dy,
    ];
    expect(tops, [...tops]..sort());
  });

  testWidgets('large text: a long value wraps instead of ending in dots, and nothing overflows', (tester) async {
    tester.view.physicalSize = const Size(375, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const value = 'Een server met een heel lange naam op zolder · 2 bronnen';
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(size: Size(375, 900), textScaler: TextScaler.linear(2)),
          child: Scaffold(
            body: DetailTechTable(
              source: DetailTechSource(label: value, server: 'x', onTap: () {}),
              audioLabel: 'Engels',
              subtitleLabel: 'Uit',
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(tester.renderObject<RenderParagraph>(find.text(value)).didExceedMaxLines, isFalse);
    // The value goes under its name, for every row alike.
    for (final (name, text) in [('Bron', value), ('Audio', 'Engels')]) {
      expect(tester.getTopLeft(find.text(text)).dx, tester.getTopLeft(find.text(name)).dx);
      expect(tester.getTopLeft(find.text(text)).dy, greaterThan(tester.getTopLeft(find.text(name)).dy));
    }
  });

  testWidgets('no labels draws nothing', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: DetailTechTable(videoLabel: null, audioLabel: null, subtitleLabel: null)),
    );
    expect(find.byType(Text), findsNothing);
  });

  test('labels follow D-01', () {
    expect(
      detailVideoLabel(MediaFileInfo(videoResolution: '4k', videoCodec: 'hevc', videoProfile: 'main 10')),
      '4K (HEVC Main 10)',
    );
    final dutch = MediaAudioTrack(id: 1, languageCode: 'nld', codec: 'eac3', channels: 6, selected: true);
    // The language name follows the device locale, not the app's.
    expect(detailAudioLabel(dutch), '${dutch.label.primary} (EAC3 5.1)');
  });

  testWidgets('rows are at least 44 pt high; a tappable row is a button for VoiceOver', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DetailTechTable(
            videoLabel: '1080p (H.264)',
            audioLabel: 'Engels (AAC stereo)',
            subtitleLabel: 'Uit',
            onSubtitleTap: () {},
          ),
        ),
      ),
    );
    for (final value in ['1080p (H.264)', 'Engels (AAC stereo)', 'Uit']) {
      final row = find.ancestor(of: find.text(value), matching: find.byType(ConstrainedBox)).first;
      expect(tester.getSize(row).height, greaterThanOrEqualTo(44), reason: value);
    }
    expect(
      tester.getSemantics(find.text('Uit')),
      isSemantics(isButton: true, hasTapAction: true, label: 'Ondertiteling\nUit'),
    );
    expect(tester.getSemantics(find.text('Engels (AAC stereo)')), isSemantics(isButton: false));
    semantics.dispose();
  });
}
