import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_source_info.dart';
import 'package:pleya/media/media_version.dart';
import 'package:pleya/models/shader_preset.dart';
import 'package:pleya/mpv/mpv.dart';
import 'package:pleya/services/apple_tv_remote_touch_service.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/theme/mono_tokens.dart';
import 'package:pleya/watch_together/providers/watch_together_provider.dart';
import 'package:pleya/widgets/video_controls/video_controls.dart';
import 'package:pleya/widgets/video_controls/desktop_video_controls.dart';
import 'package:pleya/widgets/video_controls/helpers/apple_tv_scrub_pan.dart';
import 'package:pleya/widgets/video_controls/widgets/video_controls_header.dart';
import 'package:pleya/widgets/video_controls/widgets/tv_quality_summary_line.dart';
import 'package:pleya/widgets/video_controls/widgets/tv_title_scrim.dart';
import 'package:pleya/widgets/video_controls/mobile_video_controls_glass.dart';
import 'package:pleya/widgets/tv/tv_page_surface.dart';
import 'package:pleya/utils/platform_detector.dart';
import 'package:pleya/widgets/video_controls/widgets/video_timeline_bar.dart';
import 'package:provider/provider.dart';
import 'package:pleya/widgets/video_controls/painters/buffer_range_painter.dart';
import 'package:pleya/widgets/video_controls/widgets/mobile_skip_zones.dart';
import 'package:pleya/widgets/video_controls/widgets/skip_marker_button.dart';
import 'package:pleya/widgets/video_controls/widgets/sync_offset_control.dart';
import 'package:pleya/widgets/video_controls/widgets/timeline_slider.dart';

import '../test_helpers/prefs.dart';
import '../test_helpers/watch_together_fakes.dart';

const _testTokens = MonoTokens(
  radiusSm: 8,
  radiusMd: 12,
  space: 8,
  fast: Duration(milliseconds: 1),
  normal: Duration(milliseconds: 1),
  slow: Duration(milliseconds: 1),
  bg: Colors.black,
  surface: Colors.black,
  surfaceElevated: Color(0xFF2F2F2F),
  outline: Colors.white24,
  text: Colors.white,
  textMuted: Colors.white70,
  isLight: false,
  accent: Color(0xFFF42B1F),
  accentAlt: Color(0xFFFFB020),
  splashFactory: NoSplash.splashFactory,
);

const _kTvSceneKey = Key('tvScene');

/// Plays a 1080p HEVC stream, so the TV quality line has something to show.
class _QualityLinePlayer extends FakeSyncPlayer {
  _QualityLinePlayer({super.playing, super.position, super.duration});

  @override
  Future<String?> getProperty(String name) async => switch (name) {
    'height' => '1080',
    'video-codec' => 'hevc',
    _ => null,
  };
}

/// The brightest pixel of the TV scene inside [rect].
Future<Color> _brightestPixel(WidgetTester tester, Rect rect) async {
  final element = tester.element(find.byKey(_kTvSceneKey));
  final result = await tester.runAsync<Color>(() async {
    final image = await captureImage(element);
    try {
      final data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
      final px = data.buffer.asUint8List();
      var best = const Color(0xFF000000);
      var bestLum = -1.0;
      for (var y = rect.top.floor(); y < rect.bottom.ceil(); y++) {
        for (var x = rect.left.floor(); x < rect.right.ceil(); x++) {
          final i = (y * image.width + x) * 4;
          final c = Color.fromARGB(255, px[i], px[i + 1], px[i + 2]);
          final lum = c.computeLuminance();
          if (lum > bestLum) {
            bestLum = lum;
            best = c;
          }
        }
      }
      return best;
    } finally {
      image.dispose();
    }
  });
  return result!;
}

/// WCAG contrast of [ink] (blended over [background] when translucent)
/// against [background].
double _contrastOverBrightest(Color background, Color ink) {
  final text = Color.alphaBlend(ink, background).computeLuminance();
  final bg = background.computeLuminance();
  return (math.max(text, bg) + 0.05) / (math.min(text, bg) + 0.05);
}

void main() {
  // ============================================================
  // PLR1: the overlay pays the title-safe inset on TV
  // ============================================================

  group('PLR1 — de spelerlaag betaalt de title-safe inset op TV', () {
    setUp(() async {
      LocaleSettings.setLocaleSync(AppLocale.en);
      await initializeDateFormatting('en');
      resetSharedPreferencesForTest();
      SettingsService.resetForTesting();
      await SettingsService.getInstance();
      TvDetectionService.debugSetAppleTVOverride(true);
    });

    tearDown(() => TvDetectionService.debugSetAppleTVOverride(null));

    /// The overlay on a 1920x1080 canvas, the way an Apple TV lays it out,
    /// with the controls shown and the video's chrome "visible".
    Future<void> pumpTvOverlay(
      WidgetTester tester, {
      Size size = const Size(1920, 1080),
      ValueChanged<double>? onBottomChromeFractionChanged,
      ValueNotifier<bool>? hasFirstFrame,
    }) async {
      final player = _QualityLinePlayer(
        playing: true,
        position: const Duration(minutes: 3, seconds: 9),
        duration: const Duration(minutes: 7),
      );
      addTearDown(player.dispose);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final watchTogether = WatchTogetherProvider();
      addTearDown(watchTogether.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider<WatchTogetherProvider>.value(
          value: watchTogether,
          child: MaterialApp(
            theme: ThemeData(extensions: const [_testTokens]),
            home: RepaintBoundary(
              key: _kTvSceneKey,
              child: ColoredBox(
                // A pure-white frame: the worst case for the title scrim.
                color: Colors.white,
                child: SizedBox(
                  width: size.width,
                  height: size.height,
                  child: Material(
                    type: MaterialType.transparency,
                    child: DesktopVideoControls(
                      player: player,
                      metadata: MediaItem(
                        id: '1',
                        backend: MediaBackend.plex,
                        kind: MediaKind.episode,
                        title: 'Curry Quest',
                        grandparentTitle: 'Bluey',
                        parentIndex: 3,
                        index: 9,
                      ),
                      chapters: const [],
                      chaptersLoaded: true,
                      seekTimeSmall: 10,
                      // ignore: no-empty-block - not exercised by these tests
                      onSeekToPreviousChapter: () {},
                      // ignore: no-empty-block - not exercised by these tests
                      onSeekToNextChapter: () {},
                      // ignore: no-empty-block - not exercised by these tests
                      onSeek: (_) {},
                      // ignore: no-empty-block - not exercised by these tests
                      onSeekEnd: (_) {},
                      getReplayIcon: (_) => Icons.replay_10,
                      getForwardIcon: (_) => Icons.forward_10,
                      useDpadNavigation: true,
                      hasFirstFrame: hasFirstFrame,
                      onBottomChromeFractionChanged: onBottomChromeFractionChanged,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
    }

    testWidgets('de titelbalk en de tijdlijn beginnen niet vóór de page inset', (tester) async {
      await pumpTvOverlay(tester);
      final inset = tvPageInset(tester.element(find.byType(DesktopVideoControls)));
      // The page inset is the token every other TV surface pays (75.48 device
      // points on an Apple TV once `_AppleTvScale` has done its work; 48 on
      // this unscaled 1080p canvas). Before PLR1 the header sat at 0 and the
      // timeline row at 24, both inside the overscan band of hoofdstuk 8.1.
      expect(inset, greaterThan(24));
      final header = tester.getTopLeft(find.byType(VideoControlsHeader));
      expect(header.dx, greaterThanOrEqualTo(inset), reason: 'title block starts at ${header.dx}');
      final timeline = tester.getTopLeft(find.byType(VideoTimelineBar));
      expect(timeline.dx, greaterThanOrEqualTo(inset), reason: 'timeline starts at ${timeline.dx}');
      final timelineRight = tester.getBottomRight(find.byType(VideoTimelineBar)).dx;
      expect(1920 - timelineRight, greaterThanOrEqualTo(inset - 1), reason: 'timeline ends at $timelineRight');
    });

    // PLR-TITLE1: on the Apple TV panel (584 logical tall, 1080 pt) the title
    // sat on scan line zero. Its top edge must clear Apple's 60 pt title-safe
    // line; pt = logical x 1080 / 584.
    testWidgets('de titel staat op TV onder de 60 pt title-safe lijn', (tester) async {
      await pumpTvOverlay(tester, size: const Size(1038, 584));
      final top = tester.getTopLeft(find.byType(VideoControlsHeader)).dy;
      expect(top * 1080 / 584, greaterThanOrEqualTo(60), reason: 'title top at $top logical');
    });

    // PLR-SCRIM1: the title block keeps 4.5:1 over a pure-white frame. The
    // scrim is horizontally uniform, so the background behind each line is
    // read from a glyph-free strip at the right edge over the same rows; the
    // brightest pixel there sets the bar.
    for (final size in const [Size(1038, 584), Size(1920, 1080)]) {
      testWidgets('titel, metaregel en kwaliteitsregel halen 4,5:1 over wit beeld (${size.width.toInt()})', (
        tester,
      ) async {
        await pumpTvOverlay(tester, size: size);
        await tester.pump();
        // The macOS test host lays the header out on one line; tvOS stacks
        // title and meta. The scrim is sized to the bar either way, so the
        // whole header band is also read against the dimmer white70 ink.
        final header = find.byType(VideoControlsHeader);
        final title = find.descendant(of: header, matching: find.byType(Text)).first;
        final quality = find.byType(TvQualitySummaryLine);
        expect(tester.getSize(quality).height, greaterThan(10), reason: 'the quality line renders');
        final ratios = <String, double>{};
        for (final (name, finder, ink) in [
          ('title', title, Colors.white),
          ('header band', header, Colors.white70),
          ('quality', quality, Colors.white70),
        ]) {
          final rows = tester.getRect(finder);
          final strip = Rect.fromLTRB(size.width - 70, rows.top, size.width - 10, rows.bottom);
          ratios[name] = _contrastOverBrightest(await _brightestPixel(tester, strip), ink);
        }
        // ignore: avoid_print - the ratios go into the register row
        print('PLR-SCRIM1 ${size.width.toInt()}x${size.height.toInt()}: $ratios');
        for (final entry in ratios.entries) {
          expect(entry.value, greaterThanOrEqualTo(4.5), reason: '${entry.key} at ${entry.value}');
        }
      });
    }

    testWidgets('Filmbeeld zet titel en kwaliteit onderaan zonder het midden te dimmen', (tester) async {
      await pumpTvOverlay(tester, size: const Size(1038, 584));
      final header = tester.getRect(find.byType(VideoControlsHeader));
      final quality = tester.getRect(find.byType(TvQualitySummaryLine));
      final timeline = tester.getRect(find.byType(VideoTimelineBar));
      expect(header.top, greaterThan(584 * 0.60));
      expect(quality.bottom, lessThan(timeline.top));
      expect(await _brightestPixel(tester, const Rect.fromLTRB(968, 150, 1028, 300)), Colors.white);
    });

    // PLR-SUBS1: the TV controls report the share of the screen their bottom
    // block covers; the player lifts sub-pos by it (rounded up) while they
    // are visible. Lifting by that share must put the subtitle bottom above
    // the title and timeline.
    testWidgets('de onderste bedieningsband meldt zijn schermaandeel op TV', (tester) async {
      final reports = <double>[];
      final hasFirstFrame = ValueNotifier(false);
      addTearDown(hasFirstFrame.dispose);
      await pumpTvOverlay(
        tester,
        size: const Size(1038, 584),
        onBottomChromeFractionChanged: reports.add,
        hasFirstFrame: hasFirstFrame,
      );
      expect(reports.last, 0);
      hasFirstFrame.value = true;
      await tester.pump();
      final fraction = reports.last;
      final titleTop = tester.getRect(find.byType(VideoControlsHeader)).top;
      final liftPercent = (fraction * 100).ceil();
      expect(fraction, inExclusiveRange(0.05, 0.5));
      expect((100 - liftPercent) / 100 * 584, lessThanOrEqualTo(titleTop), reason: 'fraction $fraction');
      // The focus animation can resize the band after its first measurement.
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      final settledFraction = reports.last;
      await tester.pump();
      expect(reports.last, settledFraction);
    });

    testWidgets('desktop rapporteert de onderste band zonder titelscrim bovenaan', (tester) async {
      TvDetectionService.debugSetAppleTVOverride(false);
      final reports = <double>[];
      await pumpTvOverlay(tester, onBottomChromeFractionChanged: reports.add);
      await tester.pump();
      expect(reports.last, greaterThan(0));
      expect(find.byType(TvTitleScrim), findsNothing);
      expect(await _brightestPixel(tester, const Rect.fromLTRB(1850, 0, 1910, 40)), Colors.white);
      final shared = playerOverlayScrim(hasFrame: true, glass: false).gradient! as LinearGradient;
      expect(shared.colors.first, Colors.black.withValues(alpha: 0.7), reason: 'desktop/mobile top fade unchanged');
    });

    testWidgets('desktop behoudt de bovenste navigatie en toont de titel bij de tijdlijn', (tester) async {
      TvDetectionService.debugSetAppleTVOverride(false);
      await pumpTvOverlay(tester);
      final navigation = find.byWidgetPredicate((widget) => widget is VideoControlsHeader && !widget.showTitle);
      final title = find.byWidgetPredicate((widget) => widget is VideoControlsHeader && widget.showTitle);
      expect(tester.getTopLeft(navigation).dy, 0);
      expect(tester.getTopLeft(title).dy, greaterThan(1080 * 0.60));
    });
  });

  TestWidgetsFlutterBinding.ensureInitialized();

  group('resolveShaderTogglePreset', () {
    test('turns shaders off when a shader is currently active', () {
      final result = resolveShaderTogglePreset(
        currentPreset: ShaderPreset.nvscalerDefault,
        savedPreset: ShaderPreset.nvscalerDefault,
        allPresets: ShaderPreset.allPresets,
      );

      expect(result, ShaderPreset.none);
    });

    test('restores the saved preset when shaders are currently off', () {
      final saved = ShaderPreset.artcnnPreset(ArtCNNModel.c4f16, ArtCNNVariant.neutral);
      final result = resolveShaderTogglePreset(
        currentPreset: ShaderPreset.none,
        savedPreset: saved,
        allPresets: ShaderPreset.allPresets,
      );

      expect(result, saved);
    });

    test('falls back to the first enabled preset when no shader is saved', () {
      final result = resolveShaderTogglePreset(
        currentPreset: ShaderPreset.none,
        savedPreset: ShaderPreset.none,
        allPresets: const [ShaderPreset.none, ShaderPreset.nvscalerDefault],
      );

      expect(result, ShaderPreset.nvscalerDefault);
    });
  });

  group('effectiveVersionQualityControls', () {
    test('clears switchable version and quality state during offline playback', () {
      final version = MediaVersion(id: 'v1', videoResolution: '1080');
      final audio = MediaAudioTrack(id: 1, languageCode: 'eng', selected: false);
      final subtitle = MediaSubtitleTrack(id: 2, languageCode: 'eng', selected: false, forced: false);

      final result = effectiveVersionQualityControls(
        isOfflinePlayback: true,
        availableVersions: [version],
        serverSupportsTranscoding: true,
        isTranscoding: true,
        sourceAudioTracks: [audio],
        selectedAudioStreamId: 1,
        sourceSubtitleTracks: [subtitle],
        selectedSubtitleStreamId: 2,
      );

      expect(result.canSwitch, isFalse);
      expect(result.availableVersions, isEmpty);
      expect(result.serverSupportsTranscoding, isFalse);
      expect(result.isTranscoding, isFalse);
      expect(result.sourceAudioTracks, isEmpty);
      expect(result.selectedAudioStreamId, isNull);
      expect(result.sourceSubtitleTracks, isEmpty);
      expect(result.selectedSubtitleStreamId, isNull);
    });

    test('keeps switchable state during online playback', () {
      final version = MediaVersion(id: 'v1', videoResolution: '1080');
      final audio = MediaAudioTrack(id: 1, languageCode: 'eng', selected: false);
      final subtitle = MediaSubtitleTrack(id: 2, languageCode: 'eng', selected: false, forced: false);

      final result = effectiveVersionQualityControls(
        isOfflinePlayback: false,
        availableVersions: [version],
        serverSupportsTranscoding: true,
        isTranscoding: true,
        sourceAudioTracks: [audio],
        selectedAudioStreamId: 1,
        sourceSubtitleTracks: [subtitle],
        selectedSubtitleStreamId: 2,
      );

      expect(result.canSwitch, isTrue);
      expect(result.availableVersions, [version]);
      expect(result.serverSupportsTranscoding, isTrue);
      expect(result.isTranscoding, isTrue);
      expect(result.sourceAudioTracks, [audio]);
      expect(result.selectedAudioStreamId, 1);
      expect(result.sourceSubtitleTracks, [subtitle]);
      expect(result.selectedSubtitleStreamId, 2);
    });
  });

  group('selectableSourceSubtitleTracks', () {
    MediaSubtitleTrack sub(int id, {String? codec, String? key}) =>
        MediaSubtitleTrack(id: id, codec: codec, key: key, languageCode: 'eng', selected: false, forced: false);

    test('returns the full list unchanged when not transcoding', () {
      final tracks = [sub(1, codec: 'srt'), sub(2, codec: 'pgs'), sub(3, codec: 'weird')];
      expect(selectableSourceSubtitleTracks(tracks, isTranscoding: false), same(tracks));
    });

    test('keeps text, image and keyed tracks while transcoding', () {
      final text = sub(1, codec: 'srt');
      final image = sub(2, codec: 'pgs');
      final keyed = sub(3, codec: 'weird', key: '/library/streams/3');
      final result = selectableSourceSubtitleTracks([text, image, keyed], isTranscoding: true);
      expect(result, [text, image, keyed]);
    });

    test('drops non-keyed unsupported codecs while transcoding', () {
      final text = sub(1, codec: 'ass');
      final unsupported = sub(2, codec: 'weird');
      final result = selectableSourceSubtitleTracks([text, unsupported], isTranscoding: true);
      expect(result, [text]);
    });
  });

  group('shouldShowSkipMarkerButton', () {
    test('does not show before the first frame is rendered', () {
      expect(
        shouldShowSkipMarkerButton(
          hasFirstFrame: false,
          hasMarker: true,
          hasPlayNextPrompt: false,
          skipButtonDismissed: false,
          controlsVisible: true,
        ),
        isFalse,
      );
    });

    test('shows after first frame when marker is active and not dismissed', () {
      expect(
        shouldShowSkipMarkerButton(
          hasFirstFrame: true,
          hasMarker: true,
          hasPlayNextPrompt: false,
          skipButtonDismissed: false,
          controlsVisible: false,
        ),
        isTrue,
      );
    });

    test('does not show when dismissed until controls are visible again', () {
      expect(
        shouldShowSkipMarkerButton(
          hasFirstFrame: true,
          hasMarker: true,
          hasPlayNextPrompt: false,
          skipButtonDismissed: true,
          controlsVisible: false,
        ),
        isFalse,
      );
      expect(
        shouldShowSkipMarkerButton(
          hasFirstFrame: true,
          hasMarker: true,
          hasPlayNextPrompt: false,
          skipButtonDismissed: true,
          controlsVisible: true,
        ),
        isTrue,
      );
    });

    test('does not show while play next prompt is active', () {
      expect(
        shouldShowSkipMarkerButton(
          hasFirstFrame: true,
          hasMarker: true,
          hasPlayNextPrompt: true,
          skipButtonDismissed: false,
          controlsVisible: true,
        ),
        isFalse,
      );
    });
  });

  group('markerCanOfferSkip', () {
    MediaMarker marker(String type) => MediaMarker(id: 1, type: type, startTimeOffset: 0, endTimeOffset: 30000);

    test('an episode intro is offered, that is what the button is for', () {
      expect(markerCanOfferSkip(marker: marker('intro'), kind: MediaKind.episode), isTrue);
    });

    test('a movie intro is not offered at all', () {
      // A movie's intro marker comes from the chapter-title fallback and can run
      // for minutes, so the button used to sit there and return on every tap.
      expect(markerCanOfferSkip(marker: marker('intro'), kind: MediaKind.movie), isFalse);
    });

    test('clips and unknown items get no intro button either', () {
      expect(markerCanOfferSkip(marker: marker('intro'), kind: MediaKind.clip), isFalse);
      expect(markerCanOfferSkip(marker: marker('unknown'), kind: MediaKind.unknown), isFalse);
    });

    test('credits stay skippable, on a movie as much as on an episode', () {
      expect(markerCanOfferSkip(marker: marker('credits'), kind: MediaKind.movie), isTrue);
      expect(markerCanOfferSkip(marker: marker('credits'), kind: MediaKind.episode), isTrue);
    });
  });

  group('shouldAutoSkipMarker', () {
    MediaMarker marker(String type) => MediaMarker(id: 1, type: type, startTimeOffset: 0, endTimeOffset: 30000);

    bool autoSkip(String type, MediaKind kind, {bool intro = true, bool credits = true}) =>
        shouldAutoSkipMarker(marker: marker(type), kind: kind, autoSkipIntro: intro, autoSkipCredits: credits);

    test('auto-skips an intro marker on an episode', () {
      expect(autoSkip('intro', MediaKind.episode), isTrue);
    });

    test('never auto-skips an intro marker on a movie', () {
      expect(autoSkip('intro', MediaKind.movie), isFalse);
    });

    test('never auto-skips an intro marker on clips or unknown items', () {
      expect(autoSkip('intro', MediaKind.clip), isFalse);
      expect(autoSkip('intro', MediaKind.unknown), isFalse);
    });

    test('respects the intro setting on episodes', () {
      expect(autoSkip('intro', MediaKind.episode, intro: false), isFalse);
    });

    test('leaves credits auto-skip untouched, including on movies', () {
      expect(autoSkip('credits', MediaKind.movie), isTrue);
      expect(autoSkip('credits', MediaKind.episode), isTrue);
    });

    test('does not auto-skip credits when the setting is off', () {
      expect(autoSkip('credits', MediaKind.movie, credits: false), isFalse);
      expect(autoSkip('credits', MediaKind.episode, credits: false), isFalse);
    });

    test('treats other marker types as intro: episode only', () {
      expect(autoSkip('recap', MediaKind.movie), isFalse);
      expect(autoSkip('recap', MediaKind.episode), isTrue);
      expect(autoSkip('recap', MediaKind.episode, intro: false), isFalse);
    });
  });

  group('handlePromptDismissBackKey', () {
    test('ignores back keys when no prompt is visible', () {
      final dismissCount = 0;

      final result = handlePromptDismissBackKey(_keyUp(LogicalKeyboardKey.goBack), null);

      expect(result, KeyEventResult.ignored);
      expect(dismissCount, 0);
    });

    test('consumes key down and dismisses on key up', () {
      var dismissCount = 0;
      void dismissPrompt() => dismissCount++;

      final downResult = handlePromptDismissBackKey(_keyDown(LogicalKeyboardKey.goBack), dismissPrompt);
      final upResult = handlePromptDismissBackKey(_keyUp(LogicalKeyboardKey.goBack), dismissPrompt);

      expect(downResult, KeyEventResult.handled);
      expect(upResult, KeyEventResult.handled);
      expect(dismissCount, 1);
    });

    test('ignores non-back keys', () {
      var dismissCount = 0;

      final result = handlePromptDismissBackKey(_keyDown(LogicalKeyboardKey.arrowLeft), () => dismissCount++);

      expect(result, KeyEventResult.ignored);
      expect(dismissCount, 0);
    });
  });

  group('SkipMarkerButton', () {
    testWidgets('tap activates skip', (tester) async {
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      var activateCount = 0;

      await _pumpSkipMarkerButton(
        tester,
        focusNode: focusNode,
        isAutoSkipActive: true,
        onActivate: () => activateCount++,
      );

      expect(find.text('Skip Intro (3)'), findsOneWidget);

      await tester.tap(find.byType(InkWell));
      await tester.pump();

      expect(activateCount, 1);
    });

    testWidgets('select activates skip', (tester) async {
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      var activateCount = 0;

      await _pumpSkipMarkerButton(
        tester,
        focusNode: focusNode,
        isAutoSkipActive: true,
        onActivate: () => activateCount++,
      );

      focusNode.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pump();

      expect(activateCount, 1);
    });

    testWidgets('d-pad down moves focus without activating', (tester) async {
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      var activateCount = 0;
      var focusDownCount = 0;

      await _pumpSkipMarkerButton(
        tester,
        focusNode: focusNode,
        isAutoSkipActive: true,
        onActivate: () => activateCount++,
        onFocusDown: () => focusDownCount++,
      );

      focusNode.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();

      expect(activateCount, 0);
      expect(focusDownCount, 1);
    });

    testWidgets('tap activates when auto-skip is inactive', (tester) async {
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      var activateCount = 0;

      await _pumpSkipMarkerButton(
        tester,
        focusNode: focusNode,
        isAutoSkipActive: false,
        onActivate: () => activateCount++,
      );

      expect(find.text('Skip Intro'), findsOneWidget);

      await tester.tap(find.byType(InkWell));
      await tester.pump();

      expect(activateCount, 1);
    });

    testWidgets('d-pad up, left and right release focus instead of dead-ending', (tester) async {
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      var exitCount = 0;

      await _pumpSkipMarkerButton(
        tester,
        focusNode: focusNode,
        isAutoSkipActive: false,
        onActivate: () {},
        onFocusExit: () => exitCount++,
      );

      focusNode.requestFocus();
      await tester.pump();

      for (final key in [LogicalKeyboardKey.arrowUp, LogicalKeyboardKey.arrowLeft, LogicalKeyboardKey.arrowRight]) {
        await tester.sendKeyEvent(key);
        await tester.pump();
      }

      expect(exitCount, 3);
    });

    testWidgets('credits at the end of the file become the next-episode button', (tester) async {
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);

      await _pumpSkipMarkerButton(
        tester,
        focusNode: focusNode,
        isAutoSkipActive: false,
        onActivate: () {},
        marker: MediaMarker(id: 2, type: 'credits', startTimeOffset: 1140000, endTimeOffset: 1200000),
        playerDuration: const Duration(minutes: 20),
        hasNextEpisode: true,
      );

      expect(find.text('Next Episode'), findsOneWidget);

      // That same label also lives on the Play Next card, so the card has to
      // win: two next-episode affordances at once is the bug this guards.
      expect(
        shouldShowSkipMarkerButton(
          hasFirstFrame: true,
          hasMarker: true,
          hasPlayNextPrompt: true,
          skipButtonDismissed: false,
          controlsVisible: false,
        ),
        isFalse,
      );
    });
  });

  group('mobileSkipZoneForTap', () {
    const size = Size(1000, 600);

    test('returns backward for left skip zone', () {
      expect(mobileSkipZoneForTap(position: const Offset(100, 300), size: size), isFalse);
    });

    test('returns forward for right skip zone', () {
      expect(mobileSkipZoneForTap(position: const Offset(900, 300), size: size), isTrue);
    });

    test('returns null outside skip zones', () {
      expect(mobileSkipZoneForTap(position: const Offset(500, 300), size: size), isNull);
      expect(mobileSkipZoneForTap(position: const Offset(100, 20), size: size), isNull);
      expect(mobileSkipZoneForTap(position: const Offset(900, 580), size: size), isNull);
    });
  });

  group('TimelineSlider', () {
    testWidgets('routes keyboard input through the custom focus handler', (tester) async {
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      var keyEvents = 0;
      var seekEvents = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              child: TimelineSlider(
                position: const Duration(minutes: 1),
                duration: const Duration(minutes: 10),
                chapters: const [],
                chaptersLoaded: true,
                focusNode: focusNode,
                onKeyEvent: (_, event) {
                  if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.arrowRight) {
                    keyEvents++;
                    return KeyEventResult.handled;
                  }
                  return KeyEventResult.ignored;
                },
                onSeek: (_) => seekEvents++,
                onSeekEnd: (_) {},
              ),
            ),
          ),
        ),
      );

      focusNode.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();

      expect(keyEvents, 1);
      expect(seekEvents, 0);
    });

    testWidgets('Apple TV draws an uninterrupted timeline without chapter markers', (tester) async {
      TvDetectionService.debugSetAppleTVOverride(true);
      addTearDown(() => TvDetectionService.debugSetAppleTVOverride(null));
      const duration = Duration(minutes: 10);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TimelineSlider(
              position: const Duration(minutes: 1),
              duration: duration,
              chapters: [MediaChapter(id: 1, startTimeOffset: 300000)],
              chaptersLoaded: true,
              bufferRanges: [BufferRange(start: Duration.zero, end: duration)],
              onSeek: (_) {},
              onSeekEnd: (_) {},
            ),
          ),
        ),
      );

      final customPaint = tester.widget<CustomPaint>(
        find.byWidgetPredicate((widget) => widget is CustomPaint && widget.painter is BufferRangePainter),
      );
      final painter = customPaint.painter! as BufferRangePainter;
      expect(painter.chapters, isEmpty);
      final track = RRect.fromRectAndRadius(const Rect.fromLTWH(0, 8, 100, 4), const Radius.circular(2));
      expect(
        (Canvas canvas) => painter.paint(canvas, const Size(100, 20)),
        paints
          ..rrect(rrect: track)
          ..rrect(rrect: track),
      );
    });

    testWidgets('does not pass chapters to painter when timeline markers are hidden', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              child: TimelineSlider(
                position: const Duration(minutes: 1),
                duration: const Duration(minutes: 10),
                chapters: [MediaChapter(id: 1, startTimeOffset: 300000)],
                chaptersLoaded: true,
                showChapterMarkersOnTimeline: false,
                onSeek: (_) {},
                onSeekEnd: (_) {},
              ),
            ),
          ),
        ),
      );

      final customPaint = tester.widget<CustomPaint>(
        find.byWidgetPredicate((widget) => widget is CustomPaint && widget.painter is BufferRangePainter),
      );

      expect((customPaint.painter! as BufferRangePainter).chapters, isEmpty);
    });

    testWidgets('clamps stale position beyond duration before building slider', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              child: TimelineSlider(
                position: const Duration(minutes: 12),
                duration: const Duration(minutes: 10),
                chapters: const [],
                chaptersLoaded: true,
                onSeek: (_) {},
                onSeekEnd: (_) {},
              ),
            ),
          ),
        ),
      );

      final slider = tester.widget<Slider>(find.byType(Slider));

      expect(slider.value, const Duration(minutes: 10).inMilliseconds.toDouble());
      expect(slider.max, const Duration(minutes: 10).inMilliseconds.toDouble());
    });

    testWidgets('clamps stale position when duration is unknown', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              child: TimelineSlider(
                position: const Duration(minutes: 12),
                duration: Duration.zero,
                chapters: const [],
                chaptersLoaded: true,
                onSeek: (_) {},
                onSeekEnd: (_) {},
              ),
            ),
          ),
        ),
      );

      final slider = tester.widget<Slider>(find.byType(Slider));

      expect(slider.value, 0.0);
      expect(slider.max, 0.0);
    });

    testWidgets('timeline bar displays pending preview position while player position is stale', (tester) async {
      final player = FakeSyncPlayer(position: const Duration(minutes: 1), duration: const Duration(minutes: 10));
      addTearDown(player.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              child: VideoTimelineBar(
                player: player,
                chapters: const [],
                chaptersLoaded: true,
                previewPosition: const Duration(minutes: 4),
                onSeek: (_) {},
                onSeekEnd: (_) {},
              ),
            ),
          ),
        ),
      );

      final slider = tester.widget<Slider>(find.byType(Slider));
      expect(slider.value, const Duration(minutes: 4).inMilliseconds.toDouble());
    });

    Future<void> pumpScrubSlider(
      WidgetTester tester, {
      required List<Duration> seeks,
      required List<Duration> seekEnds,
      Duration duration = const Duration(minutes: 10),
      bool enabled = true,
      VoidCallback? onScrubStart,
      VoidCallback? onScrubEnd,
      Widget Function(Widget child)? wrap,
    }) async {
      Widget slider = SizedBox(
        width: 400,
        child: TimelineSlider(
          position: const Duration(minutes: 1),
          duration: duration,
          chapters: const [],
          chaptersLoaded: true,
          enabled: enabled,
          onSeek: seeks.add,
          onSeekEnd: seekEnds.add,
          onScrubStart: onScrubStart,
          onScrubEnd: onScrubEnd,
        ),
      );
      if (wrap != null) slider = wrap(slider);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: Center(child: slider)),
        ),
      );
    }

    testWidgets('touch drag survives tooltip appearance and finalizes once', (tester) async {
      final seeks = <Duration>[];
      final seekEnds = <Duration>[];
      var scrubStarts = 0;
      var scrubEnds = 0;
      await pumpScrubSlider(
        tester,
        seeks: seeks,
        seekEnds: seekEnds,
        onScrubStart: () => scrubStarts++,
        onScrubEnd: () => scrubEnds++,
      );

      // Down at the center (200/400 → 5min), drag +100px (→ 7.5min). The
      // first scrub event makes the tooltip appear; the drag must keep
      // tracking through that rebuild and finalize exactly once.
      final gesture = await tester.startGesture(tester.getCenter(find.byType(TimelineSlider)));
      await tester.pump();
      await gesture.moveBy(const Offset(50, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(50, 0));
      await tester.pump();
      await gesture.up();
      await tester.pump();

      expect(seeks, isNotEmpty);
      expect(seekEnds, hasLength(1));
      expect(scrubStarts, 1);
      expect(scrubEnds, 1);
      expect(seekEnds.single.inMilliseconds, closeTo(const Duration(minutes: 7, seconds: 30).inMilliseconds, 2000));
    });

    // The scrub lifecycle for keyboard/remote input is owned by
    // DesktopVideoControls (see the scrub-mode group below); the slider itself
    // only reports drag scrubs, so key events must leave it silent.
    testWidgets('keyboard input does not start a scrub lifecycle in the slider', (tester) async {
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      var scrubStarts = 0;
      var scrubEnds = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              child: TimelineSlider(
                position: const Duration(minutes: 1),
                duration: const Duration(minutes: 10),
                chapters: const [],
                chaptersLoaded: true,
                focusNode: focusNode,
                onKeyEvent: (_, event) => KeyEventResult.handled,
                onSeek: (_) {},
                onSeekEnd: (_) {},
                onScrubStart: () => scrubStarts++,
                onScrubEnd: () => scrubEnds++,
              ),
            ),
          ),
        ),
      );

      focusNode.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();

      expect(scrubStarts, 0);
      expect(scrubEnds, 0);
    });

    testWidgets('disposing mid-drag ends the scrub lifecycle', (tester) async {
      final seeks = <Duration>[];
      final seekEnds = <Duration>[];
      var scrubStarts = 0;
      var scrubEnds = 0;
      await pumpScrubSlider(
        tester,
        seeks: seeks,
        seekEnds: seekEnds,
        onScrubStart: () => scrubStarts++,
        onScrubEnd: () => scrubEnds++,
      );

      final gesture = await tester.startGesture(tester.getCenter(find.byType(TimelineSlider)));
      await tester.pump();
      expect(scrubStarts, 1);
      expect(scrubEnds, 0);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await gesture.cancel();

      expect(scrubEnds, 1);
    });

    testWidgets('tap seeks to the tapped position', (tester) async {
      final seeks = <Duration>[];
      final seekEnds = <Duration>[];
      await pumpScrubSlider(tester, seeks: seeks, seekEnds: seekEnds);

      final topLeft = tester.getTopLeft(find.byType(TimelineSlider));
      final size = tester.getSize(find.byType(TimelineSlider));
      final gesture = await tester.startGesture(Offset(topLeft.dx + size.width * 0.75, topLeft.dy + size.height / 2));
      await tester.pump();
      await gesture.up();
      await tester.pump();

      expect(seekEnds, hasLength(1));
      expect(seekEnds.single.inMilliseconds, closeTo(const Duration(minutes: 7, seconds: 30).inMilliseconds, 2000));
    });

    testWidgets('drag starting on the slider is never stolen by ancestor recognizers', (tester) async {
      final seeks = <Duration>[];
      final seekEnds = <Duration>[];
      var verticalDragUpdates = 0;
      var longPresses = 0;
      await pumpScrubSlider(
        tester,
        seeks: seeks,
        seekEnds: seekEnds,
        wrap: (child) => GestureDetector(
          behavior: HitTestBehavior.translucent,
          onVerticalDragUpdate: (_) => verticalDragUpdates++,
          onLongPressStart: (_) => longPresses++,
          child: child,
        ),
      );

      // Press-aim-drag: hold past the long-press deadline, then drag with a
      // vertical-dominant start. Without the eager claim, the long-press or
      // the vertical recognizer wins and the scrub is eaten.
      final gesture = await tester.startGesture(tester.getCenter(find.byType(TimelineSlider)));
      await tester.pump(const Duration(milliseconds: 600));
      for (var i = 0; i < 4; i++) {
        await gesture.moveBy(const Offset(8, 12));
        await tester.pump();
      }
      await gesture.moveBy(const Offset(50, 0));
      await tester.pump();
      await gesture.up();
      await tester.pump();

      expect(seekEnds, hasLength(1));
      expect(verticalDragUpdates, 0);
      expect(longPresses, 0);
    });

    testWidgets('ignores input when disabled', (tester) async {
      final seeks = <Duration>[];
      final seekEnds = <Duration>[];
      await pumpScrubSlider(tester, seeks: seeks, seekEnds: seekEnds, enabled: false);

      final gesture = await tester.startGesture(tester.getCenter(find.byType(TimelineSlider)));
      await tester.pump();
      await gesture.moveBy(const Offset(50, 0));
      await tester.pump();
      await gesture.up();
      await tester.pump();

      expect(seeks, isEmpty);
      expect(seekEnds, isEmpty);
    });

    testWidgets('ignores input when duration is unknown', (tester) async {
      final seeks = <Duration>[];
      final seekEnds = <Duration>[];
      await pumpScrubSlider(tester, seeks: seeks, seekEnds: seekEnds, duration: Duration.zero);

      final gesture = await tester.startGesture(tester.getCenter(find.byType(TimelineSlider)));
      await tester.pump();
      await gesture.moveBy(const Offset(50, 0));
      await tester.pump();
      await gesture.up();
      await tester.pump();

      expect(seeks, isEmpty);
      expect(seekEnds, isEmpty);
    });

    testWidgets('second finger is ignored mid-drag', (tester) async {
      final seeks = <Duration>[];
      final seekEnds = <Duration>[];
      await pumpScrubSlider(tester, seeks: seeks, seekEnds: seekEnds);

      final center = tester.getCenter(find.byType(TimelineSlider));
      final first = await tester.startGesture(center);
      await tester.pump();
      final seeksAfterDown = seeks.length;

      final second = await tester.startGesture(center + const Offset(100, 0));
      await tester.pump();
      await second.moveBy(const Offset(-80, 0));
      await tester.pump();
      expect(seeks.length, seeksAfterDown, reason: 'second pointer must not drive the scrub');

      await first.moveBy(const Offset(40, 0));
      await tester.pump();
      await first.up();
      await second.up();
      await tester.pump();

      // 240/400 of 10min → 6min: follows the first pointer only.
      expect(seekEnds, hasLength(1));
      expect(seekEnds.single.inMilliseconds, closeTo(const Duration(minutes: 6).inMilliseconds, 2000));
    });
  });

  group('seekMultiplierForStreak', () {
    test('a lone press seeks by exactly the configured step', () {
      expect(seekMultiplierForStreak(0), 1.0);
    });

    test('quickly repeated presses climb the acceleration tiers', () {
      expect(seekMultiplierForStreak(1), 1.5);
      expect(seekMultiplierForStreak(5), 1.5);
      expect(seekMultiplierForStreak(6), 3.0);
      expect(seekMultiplierForStreak(15), 3.0);
      expect(seekMultiplierForStreak(16), 6.0);
      expect(seekMultiplierForStreak(30), 6.0);
      expect(seekMultiplierForStreak(31), 10.0);
    });
  });

  group('DesktopVideoControls scrub mode', () {
    late FakeSyncPlayer player;
    late List<Duration> seeks;
    late List<Duration> seekEnds;
    late List<String> scrubLifecycle;

    setUp(() async {
      LocaleSettings.setLocaleSync(AppLocale.en);
      await initializeDateFormatting('en');
      resetSharedPreferencesForTest();
      SettingsService.resetForTesting();
      await SettingsService.getInstance();
      seeks = [];
      seekEnds = [];
      scrubLifecycle = [];
    });

    tearDown(() => player.dispose());

    Future<DesktopVideoControlsState> pumpControls(WidgetTester tester, {required bool playing}) async {
      player = FakeSyncPlayer(
        playing: playing,
        position: const Duration(minutes: 5),
        duration: const Duration(minutes: 10),
      );
      tester.view.physicalSize = const Size(1600, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final controlsKey = GlobalKey<DesktopVideoControlsState>();
      final watchTogether = WatchTogetherProvider();
      addTearDown(watchTogether.dispose);
      // Bind the recorders to locals: the tree is disposed after the next
      // test's setUp has already swapped in fresh lists.
      final recordedSeeks = seeks;
      final recordedSeekEnds = seekEnds;
      final recordedLifecycle = scrubLifecycle;
      await tester.pumpWidget(
        ChangeNotifierProvider<WatchTogetherProvider>.value(
          value: watchTogether,
          child: MaterialApp(
            theme: ThemeData(extensions: const [_testTokens]),
            home: Scaffold(
              body: SizedBox(
                width: 1600,
                height: 900,
                child: DesktopVideoControls(
                  key: controlsKey,
                  player: player,
                  metadata: MediaItem(id: '1', backend: MediaBackend.plex, kind: MediaKind.movie, title: 'Test'),
                  chapters: const [],
                  chaptersLoaded: true,
                  seekTimeSmall: 10,
                  // ignore: no-empty-block - not exercised by these tests
                  onSeekToPreviousChapter: () {},
                  // ignore: no-empty-block - not exercised by these tests
                  onSeekToNextChapter: () {},
                  onSeek: recordedSeeks.add,
                  onSeekEnd: recordedSeekEnds.add,
                  onScrubStart: () => recordedLifecycle.add('start'),
                  onScrubEnd: () => recordedLifecycle.add('end'),
                  getReplayIcon: (_) => Icons.replay_10,
                  getForwardIcon: (_) => Icons.forward_10,
                  useDpadNavigation: true,
                ),
              ),
            ),
          ),
        ),
      );
      final state = controlsKey.currentState!;
      state.requestTimelineFocus();
      await tester.pump();
      return state;
    }

    Duration sliderPosition(WidgetTester tester) {
      final slider = tester.widget<Slider>(find.byType(Slider).first);
      return Duration(milliseconds: slider.value.round());
    }

    testWidgets('select on the focused timeline pauses and opens a preview', (tester) async {
      await pumpControls(tester, playing: true);

      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pump();

      expect(player.commandLog, contains('pause'));
      expect(scrubLifecycle, ['start']);
      expect(seeks, isEmpty);
      expect(seekEnds, isEmpty);
    });

    testWidgets('arrow keys move the preview without seeking, select commits once', (tester) async {
      await pumpControls(tester, playing: true);

      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pump();
      for (var i = 0; i < 3; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
      }

      expect(seeks, isEmpty);
      expect(seekEnds, isEmpty);
      final previewed = sliderPosition(tester);
      expect(previewed, greaterThan(const Duration(minutes: 5)));

      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pump();

      expect(seekEnds, hasLength(1));
      expect(seekEnds.single, previewed);
      expect(scrubLifecycle, ['start', 'end']);
      // Entering the scrub mode did the pausing, so confirming resumes.
      expect(player.commandLog.last, 'play');
    });

    testWidgets('back cancels the preview without seeking', (tester) async {
      await pumpControls(tester, playing: true);

      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(sliderPosition(tester), lessThan(const Duration(minutes: 5)));

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();

      expect(seeks, isEmpty);
      expect(seekEnds, isEmpty);
      expect(sliderPosition(tester), const Duration(minutes: 5));
      expect(scrubLifecycle, ['start', 'end']);
      expect(player.commandLog.last, 'play');
    });

    testWidgets('arrow keys on playing video keep seeking immediately', (tester) async {
      await pumpControls(tester, playing: true);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();

      expect(seeks, hasLength(1));
      expect(seeks.single, const Duration(minutes: 5, seconds: 10));
      expect(scrubLifecycle, isEmpty);
      expect(player.commandLog, isNot(contains('pause')));
    });

    testWidgets('arrow keys on paused video open the preview instead of seeking', (tester) async {
      await pumpControls(tester, playing: false);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();

      expect(seeks, isEmpty);
      expect(scrubLifecycle, ['start']);
      expect(sliderPosition(tester), const Duration(minutes: 5, seconds: 10));
      // The user paused, so confirming must not start playback again.
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pump();
      expect(seekEnds, hasLength(1));
      expect(player.commandLog, isNot(contains('play')));
    });

    testWidgets('repeated clicks accelerate the seek step', (tester) async {
      await pumpControls(tester, playing: true);

      for (var i = 0; i < 8; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
      }

      expect(seeks, hasLength(8));
      final firstStep = seeks.first - const Duration(minutes: 5);
      final lastStep = seeks.last - const Duration(minutes: 5);
      expect(firstStep, const Duration(seconds: 10));
      expect(lastStep, greaterThan(const Duration(seconds: 10)));
    });

    // SCRUB1: Apple TV, vrij scrubben met de pan van het touchoppervlak. Een
    // eigen service met een gestuurde klok, zodat de gain vastligt.
    group('Apple TV pan', () {
      late AppleTvRemoteTouchService touch;
      late DateTime now;
      const fullTravel = AppleTvRemoteTouchService.scrubPanFullTravel;
      const tenMinutes = Duration(minutes: 10);

      Duration mapped(double dx, double speed) =>
          appleTvScrubPanDelta(dx: dx, speed: speed, fullTravel: fullTravel, duration: tenMinutes);

      Future<void> send(String type, double x) => touch.handleMessage({'type': type, 'x': x, 'y': 540.0});

      /// A pan with 100 ms between samples: every sample after the slop one
      /// is alone in the speed window, so it arrives at speed 0 (gain 1).
      Future<void> slowPan(WidgetTester tester, List<double> xs) async {
        await send('started', 960);
        for (final x in xs) {
          now = now.add(const Duration(milliseconds: 100));
          await send('move', x);
        }
        await send('ended', xs.last);
        now = now.add(const Duration(milliseconds: 400));
        await tester.pump();
      }

      setUp(() {
        now = DateTime(2026, 9, 25, 12);
        touch = AppleTvRemoteTouchService(
          simulateKeyPress: (_) {},
          simulateKeyDown: (_) {},
          simulateKeyUp: (_) {},
          scheduleFrame: () {},
          now: () => now,
        );
        AppleTvRemoteTouchService.debugInstanceOverride = touch;
        TvDetectionService.debugSetAppleTVOverride(true);
      });
      tearDown(() {
        AppleTvRemoteTouchService.debugInstanceOverride = null;
        TvDetectionService.debugSetAppleTVOverride(null);
      });

      Future<void> enterScrub(WidgetTester tester) async {
        await pumpControls(tester, playing: true);
        await tester.sendKeyEvent(LogicalKeyboardKey.select);
        await tester.pump();
        expect(touch.isScrubPanActive, isTrue);
      }

      testWidgets('paused touchpad preview starts playback when confirmed', (tester) async {
        await pumpControls(tester, playing: false);
        await tester.sendKeyEvent(LogicalKeyboardKey.select);
        await tester.pump();
        await slowPan(tester, [1000, 1200, 1360]);
        final previewed = sliderPosition(tester);
        expect(previewed, greaterThan(const Duration(minutes: 5)));
        expect(player.commandLog, isNot(contains('play')));
        await tester.sendKeyEvent(LogicalKeyboardKey.select);
        await tester.pump();
        expect(seekEnds, [previewed]);
        expect(player.commandLog.last, 'play');
      });

      testWidgets('paused touchpad preview stays paused when cancelled', (tester) async {
        await pumpControls(tester, playing: false);
        await tester.sendKeyEvent(LogicalKeyboardKey.select);
        await tester.pump();
        await slowPan(tester, [1000, 1200, 1360]);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        expect(seekEnds, isEmpty);
        expect(player.commandLog, isNot(contains('play')));
      });

      testWidgets('één veeg verplaatst de cursor evenredig, zonder seek', (tester) async {
        await enterScrub(tester);

        await slowPan(tester, [1000, 1200, 1360]);

        final expected = const Duration(minutes: 5) + mapped(40, 0) + mapped(200, 0) + mapped(160, 0);
        expect(sliderPosition(tester), expected);
        expect(expected, greaterThan(const Duration(minutes: 5, seconds: 10)));
        expect(seeks, isEmpty);
        expect(seekEnds, isEmpty);
      });

      testWidgets('een snelle veeg gaat verder dan een langzame', (tester) async {
        await enterScrub(tester);
        await send('started', 960);
        for (final x in [1000.0, 1100.0, 1200.0]) {
          now = now.add(const Duration(milliseconds: 16));
          await send('move', x);
        }
        await send('ended', 1200);
        await tester.pump();

        final fast = sliderPosition(tester) - const Duration(minutes: 5);
        expect(fast, greaterThan(mapped(240, 0)));
      });

      testWidgets('de cursor klemt op 0 en op de duur', (tester) async {
        await enterScrub(tester);

        for (var i = 0; i < 12; i++) {
          await slowPan(tester, [1400, 1900]);
        }
        expect(sliderPosition(tester), tenMinutes);

        for (var i = 0; i < 24; i++) {
          await slowPan(tester, [500, 0]);
        }
        expect(sliderPosition(tester), Duration.zero);
      });

      testWidgets('klik zet door naar de cursor en speelt verder', (tester) async {
        await enterScrub(tester);
        await slowPan(tester, [700, 400]);
        final previewed = sliderPosition(tester);
        expect(previewed, lessThan(const Duration(minutes: 5)));

        await tester.sendKeyEvent(LogicalKeyboardKey.select);
        await tester.pump();

        expect(seekEnds, [previewed]);
        expect(player.commandLog.last, 'play');
        expect(touch.isScrubPanActive, isFalse);
      });

      testWidgets('Menu annuleert naar de oorspronkelijke positie', (tester) async {
        await enterScrub(tester);
        await slowPan(tester, [1200, 1500]);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();

        expect(seeks, isEmpty);
        expect(seekEnds, isEmpty);
        expect(sliderPosition(tester), const Duration(minutes: 5));
        expect(touch.isScrubPanActive, isFalse);
      });

      testWidgets('een ringdruk stapt nog steeds één stap vanaf de cursor', (tester) async {
        await enterScrub(tester);
        await slowPan(tester, [1200]);
        final afterPan = sliderPosition(tester);

        await send('started', 960);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await send('ended', 962);
        await tester.pump();

        expect(sliderPosition(tester), afterPan + const Duration(seconds: 10));
        expect(seeks, isEmpty);
      });

      testWidgets('een vroege systeempijl telt niet op bij de pan', (tester) async {
        await enterScrub(tester);

        await send('started', 960);
        now = now.add(const Duration(milliseconds: 100));
        await send('move', 1000);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        now = now.add(const Duration(milliseconds: 100));
        await send('move', 1300);
        await send('ended', 1300);
        await tester.pump();

        expect(sliderPosition(tester), const Duration(minutes: 5) + mapped(40, 0) + mapped(300, 0));
      });

      // Probe E: klikken met de duim al op het oppervlak en in dezelfde
      // aanraking doorvegen. Er volgt geen touch-down, dus de basis moet bij
      // de klik vastliggen, vóór de vroege systeempijl.
      testWidgets('klik met de vinger neer: een vroege systeempijl telt niet op bij de pan', (tester) async {
        await pumpControls(tester, playing: true);
        await send('started', 960);
        await tester.sendKeyEvent(LogicalKeyboardKey.select);
        await tester.pump();
        expect(touch.isScrubPanActive, isTrue);

        now = now.add(const Duration(milliseconds: 100));
        await send('move', 970);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        now = now.add(const Duration(milliseconds: 100));
        await send('move', 1300);
        await send('ended', 1300);
        await tester.pump();

        expect(sliderPosition(tester), const Duration(minutes: 5) + mapped(340, 0));
      });
    });

    testWidgets('buiten Apple TV neemt de scrub de pan niet over', (tester) async {
      TvDetectionService.debugSetAppleTVOverride(false);
      addTearDown(() => TvDetectionService.debugSetAppleTVOverride(null));
      await pumpControls(tester, playing: true);
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pump();

      expect(AppleTvRemoteTouchService.instance.isScrubPanActive, isFalse);
    });
  });

  group('appleTvScrubPanDelta', () {
    const tenMinutes = Duration(minutes: 10);
    Duration delta(double dx, {double speed = 0, double fullTravel = 1920, Duration duration = tenMinutes}) =>
        appleTvScrubPanDelta(dx: dx, speed: speed, fullTravel: fullTravel, duration: duration);

    test('is evenredig met de afgelegde afstand', () {
      // Een vijfde van tien minuten per volle veeg.
      expect(delta(960), const Duration(minutes: 1));
      expect(delta(480), const Duration(seconds: 30));
      expect(delta(-480), const Duration(seconds: -30));
    });

    test('een snelle veeg gaat verder dan een langzame, tot vier keer', () {
      expect(delta(20, speed: 2), delta(20) * 2);
      expect(delta(480, speed: 100), delta(480) * 4);
    });

    test('lange film: een volle veeg is hooguit tien minuten zonder versnelling', () {
      expect(delta(1920, duration: const Duration(hours: 3)), const Duration(minutes: 10));
    });

    test('rekent in de eenheid van de service, niet in schermbreedte', () {
      expect(AppleTvRemoteTouchService.scrubPanFullTravel, 1920);
    });

    test('geen bereik of duur geeft geen beweging', () {
      expect(delta(100, fullTravel: 0), Duration.zero);
      expect(delta(100, duration: Duration.zero), Duration.zero);
    });
  });

  group('shouldSkipDuplicateTimelineSeek', () {
    test('skips a matching non-transcode final seek', () {
      expect(
        shouldSkipDuplicateTimelineSeek(
          isTranscoding: false,
          lastDispatchedSeek: const Duration(minutes: 7, seconds: 30),
          finalSeek: const Duration(minutes: 7, seconds: 30),
        ),
        isTrue,
      );
    });

    test('does not skip matching transcode seek', () {
      expect(
        shouldSkipDuplicateTimelineSeek(
          isTranscoding: true,
          lastDispatchedSeek: const Duration(minutes: 7, seconds: 30),
          finalSeek: const Duration(minutes: 7, seconds: 30),
        ),
        isFalse,
      );
    });

    test('does not skip when no matching seek was already dispatched', () {
      expect(
        shouldSkipDuplicateTimelineSeek(
          isTranscoding: false,
          lastDispatchedSeek: const Duration(minutes: 7),
          finalSeek: const Duration(minutes: 7, seconds: 30),
        ),
        isFalse,
      );
      expect(
        shouldSkipDuplicateTimelineSeek(
          isTranscoding: false,
          lastDispatchedSeek: null,
          finalSeek: const Duration(minutes: 7, seconds: 30),
        ),
        isFalse,
      );
    });
  });

  group('SyncOffsetControl', () {
    testWidgets('uses 100ms slider steps without rendering tick marks', (tester) async {
      LocaleSettings.setLocaleSync(AppLocale.en);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(extensions: const [_testTokens]),
          home: Scaffold(
            body: SizedBox(
              width: 700,
              child: SyncOffsetControl(
                player: _FakeSyncPlayer(),
                propertyName: 'sub-delay',
                initialOffset: 0,
                labelText: 'Subtitles',
                onOffsetChanged: (_) async {},
                compact: true,
              ),
            ),
          ),
        ),
      );

      final slider = tester.widget<Slider>(find.byType(Slider));
      final sliderTheme = tester.widget<SliderTheme>(
        find.ancestor(of: find.byType(Slider), matching: find.byType(SliderTheme)).first,
      );

      expect(slider.min, -60000);
      expect(slider.max, 60000);
      expect(slider.divisions, 1200);
      expect((slider.max - slider.min) / slider.divisions!, 100);
      expect(sliderTheme.data.tickMarkShape, same(SliderTickMarkShape.noTickMark));
    });
  });
}

KeyDownEvent _keyDown(LogicalKeyboardKey key) {
  return KeyDownEvent(physicalKey: PhysicalKeyboardKey.escape, logicalKey: key, timeStamp: Duration.zero);
}

KeyUpEvent _keyUp(LogicalKeyboardKey key) {
  return KeyUpEvent(physicalKey: PhysicalKeyboardKey.escape, logicalKey: key, timeStamp: Duration.zero);
}

Future<void> _pumpSkipMarkerButton(
  WidgetTester tester, {
  required FocusNode focusNode,
  required bool isAutoSkipActive,
  required VoidCallback onActivate,
  VoidCallback? onFocusDown,
  VoidCallback? onFocusExit,
  MediaMarker? marker,
  Duration playerDuration = const Duration(minutes: 20),
  bool hasNextEpisode = false,
}) {
  return tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(extensions: const [_testTokens]),
      home: Scaffold(
        body: Center(
          child: SkipMarkerButton(
            marker: marker ?? MediaMarker(id: 1, type: 'intro', startTimeOffset: 10000, endTimeOffset: 45000),
            playerDuration: playerDuration,
            hasNextEpisode: hasNextEpisode,
            isAutoSkipActive: isAutoSkipActive,
            shouldShowAutoSkip: true,
            autoSkipDelay: 5,
            autoSkipProgress: 0.4,
            focusNode: focusNode,
            onActivate: onActivate,
            onFocusDown: onFocusDown ?? () {},
            onFocusExit: onFocusExit ?? () {},
          ),
        ),
      ),
    ),
  );
}

class _FakeSyncPlayer implements Player {
  @override
  PlayerState get state => PlayerState();

  @override
  Future<void> setProperty(String name, String value) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
