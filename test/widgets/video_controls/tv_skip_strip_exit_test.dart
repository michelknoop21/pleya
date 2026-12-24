import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_source_info.dart';
import 'package:pleya/media/play_queue.dart';
import 'package:pleya/providers/playback_state_provider.dart';
import 'package:pleya/widgets/video_controls/desktop_video_controls.dart';
import 'package:pleya/widgets/video_controls/player_corner_offset.dart';
import 'package:pleya/widgets/video_controls/video_controls.dart';
import 'package:pleya/widgets/video_controls/widgets/content_strip.dart';
import 'package:pleya/widgets/video_controls/widgets/skip_marker_button.dart';
import 'package:pleya/widgets/video_controls/widgets/video_timeline_bar.dart';
import 'package:provider/provider.dart';

import 'tv_player_harness.dart';

/// AN-6b: leaving Skip Intro while the chapter or queue strip is open landed on
/// the player root, which swallows every arrow as long as the chrome is up.
const _skipLabel = 'SkipMarkerButton';
const _rootLabel = 'PlayerControlsRoot';

String? _focusLabel() => FocusManager.instance.primaryFocus?.debugLabel;

final _chapters = [
  MediaChapter(id: 1, startTimeOffset: 0, endTimeOffset: 60000, title: 'Hoofdstuk 1'),
  MediaChapter(id: 2, startTimeOffset: 60000, title: 'Hoofdstuk 2'),
];
final _longStrip = [
  for (var i = 0; i < 12; i++) MediaChapter(id: i, startTimeOffset: i * 60000, title: 'Hoofdstuk ${i + 1}'),
];
final _intro = [MediaMarker(id: 1, type: 'intro', startTimeOffset: 0, endTimeOffset: 90000)];

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

/// Opens the strip on the bar, lets the marker appear, and walks Right onto the
/// skip button.
Future<TvPlayerRig> _pumpOnSkipButton(
  WidgetTester tester, {
  required Size canvas,
  FocusNode? cornerCard,
  String title = 'Titel',
  List<MediaChapter>? chapters,
}) async {
  final rig = await pumpTvPlayer(
    tester,
    kind: MediaKind.episode,
    position: const Duration(seconds: 30),
    visible: true,
    canvas: canvas,
    cornerCardEntryFocusNode: cornerCard,
    title: title,
  );
  final strip = chapters ?? _chapters;
  final dynamic controls = tester.state(find.byType(PlexVideoControls));
  controls.debugApplyPlaybackExtras(PlaybackExtras(chapters: strip, markers: const []));
  await tester.pump();
  (tester.state(find.byType(DesktopVideoControls)) as dynamic).showContentStrip();
  await tester.pumpAndSettle();
  expect(_focusLabel(), 'ChapterFocus0');

  controls.debugApplyPlaybackExtras(PlaybackExtras(chapters: strip, markers: _intro));
  await tester.pumpAndSettle();
  expect(find.byType(SkipMarkerButton), findsOneWidget);
  expect(rig.chrome.contentStripVisible, isTrue);
  for (var i = 0; i < strip.length && _focusLabel() != _skipLabel; i++) {
    await _press(tester, LogicalKeyboardKey.arrowRight);
  }
  expect(_focusLabel(), _skipLabel);
  return rig;
}

void main() {
  for (final (tv, appleTv, canvas) in [('Apple TV', true, appleTvCanvas), ('Android TV', false, androidTvCanvas)]) {
    group('AN-6b: Skip Intro beside an open strip, $tv', () {
      setUpTvPlayerEnvironment(appleTv: appleTv);

      for (final exit in [LogicalKeyboardKey.arrowLeft, LogicalKeyboardKey.arrowUp, LogicalKeyboardKey.arrowRight]) {
        testWidgets('${exit.keyLabel} returns to the strip, and arrows and OK keep working', (tester) async {
          final rig = await _pumpOnSkipButton(tester, canvas: canvas);

          await _press(tester, exit);
          expect(_focusLabel(), 'ChapterFocus1', reason: 'the chapter next to the button');
          expect(rig.chrome.contentStripVisible, isTrue);

          await _press(tester, LogicalKeyboardKey.arrowLeft);
          expect(_focusLabel(), 'ChapterFocus0');
          await _press(tester, LogicalKeyboardKey.arrowRight);
          await _press(tester, LogicalKeyboardKey.arrowRight);
          expect(_focusLabel(), _skipLabel, reason: 'the button stays reachable');
          await _press(tester, exit);
          expect(_focusLabel(), 'ChapterFocus1');

          await _press(tester, LogicalKeyboardKey.select);
          expect(rig.player.commandLog, contains('seek:60000'));

          await _press(tester, LogicalKeyboardKey.arrowUp);
          expect(rig.chrome.contentStripVisible, isFalse);
          expect(_focusLabel(), 'PlayPause');
          // Android TV hides a paused bar after a while; that timer is running.
          rig.chrome.cancelAutoHide();
        });
      }

      testWidgets('Down returns to the strip, and a marker that ends under focus lands on the current chapter', (
        tester,
      ) async {
        final rig = await _pumpOnSkipButton(tester, canvas: canvas);
        await _press(tester, LogicalKeyboardKey.arrowDown);
        expect(_focusLabel(), 'ChapterFocus1');

        await _press(tester, LogicalKeyboardKey.arrowRight);
        expect(_focusLabel(), _skipLabel);
        (tester.state(find.byType(PlexVideoControls)) as dynamic).debugApplyPlaybackExtras(
          PlaybackExtras(chapters: _chapters, markers: const []),
        );
        await tester.pumpAndSettle();
        expect(find.byType(SkipMarkerButton), findsNothing);
        // Not the chapter beside the button: playback moved on by itself, and the
        // strip recentres on what plays, so on a long strip that chapter goes.
        expect(_focusLabel(), 'ChapterFocus0');
        expect(rig.chrome.contentStripVisible, isTrue);
      });

      testWidgets('with a corner card beside it Right goes to the card', (tester) async {
        final card = FocusNode(debugLabel: 'CornerCard');
        addTearDown(card.dispose);
        await _pumpOnSkipButton(tester, canvas: canvas, cornerCard: card);
        // Two lanes stay free: one for the button, one for the card.
        expect(
          tester.getRect(find.byType(ContentStrip)).right,
          lessThan(tester.getRect(find.byType(SkipMarkerButton)).left),
        );
        await _press(tester, LogicalKeyboardKey.arrowRight);
        expect(_focusLabel(), 'CornerCard');
      });

      // Twelve chapters do not fit: at the end of the strip the current chapter is
      // scrolled away and not built, so asking it for focus does nothing.
      for (final key in [
        LogicalKeyboardKey.arrowLeft,
        LogicalKeyboardKey.arrowUp,
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.arrowDown,
      ]) {
        testWidgets('a strip longer than the screen: ${key.keyLabel} returns to its last chapter', (tester) async {
          await _pumpOnSkipButton(tester, canvas: canvas, chapters: _longStrip);
          await _press(tester, key);
          expect(_focusLabel(), 'ChapterFocus11');
          await _press(tester, LogicalKeyboardKey.arrowLeft);
          expect(_focusLabel(), 'ChapterFocus10');
        });
      }

      testWidgets('Left lands on the current chapter once the strip scrolled back to it', (tester) async {
        await _pumpOnSkipButton(tester, canvas: canvas, chapters: _longStrip);
        // What playback does when the next chapter starts: the strip recentres.
        final scrollable = find.descendant(of: find.byType(ContentStrip), matching: find.byType(Scrollable));
        tester.state<ScrollableState>(scrollable).position.jumpTo(0);
        await tester.pumpAndSettle();
        await _press(tester, LogicalKeyboardKey.arrowLeft);
        expect(_focusLabel(), 'ChapterFocus0', reason: 'the last chapter is no longer built');
      });

      for (final count in [6, 8, 12]) {
        for (final how in ['OK', 'the marker ending']) {
          testWidgets('$count chapters: $how lands on the chapter that plays, and the remote works', (tester) async {
            final chapters = _longStrip.take(count).toList();
            final rig = await _pumpOnSkipButton(tester, canvas: canvas, chapters: chapters);
            if (how == 'OK') {
              await _press(tester, LogicalKeyboardKey.select);
              expect(rig.player.commandLog, contains('seek:90000'));
            } else {
              rig.player.setPosition(const Duration(seconds: 91));
              await tester.pumpAndSettle();
            }
            expect(find.byType(SkipMarkerButton), findsNothing);
            expect(_focusLabel(), 'ChapterFocus1');
            await _press(tester, LogicalKeyboardKey.arrowLeft);
            expect(_focusLabel(), 'ChapterFocus0');
            await _press(tester, LogicalKeyboardKey.arrowRight);
            await _press(tester, LogicalKeyboardKey.arrowRight);
            expect(_focusLabel(), 'ChapterFocus2');
            await _press(tester, LogicalKeyboardKey.select);
            expect(rig.player.commandLog, contains('seek:120000'));
            expect(_focusLabel(), 'ChapterFocus2');
            await _press(tester, LogicalKeyboardKey.arrowUp);
            expect(rig.chrome.contentStripVisible, isFalse);
            expect(_focusLabel(), 'PlayPause');
            rig.chrome.cancelAutoHide();
          });
        }
      }

      testWidgets('a chapter boundary passed while browsing does not cost the focus after the skip', (tester) async {
        final rig = await _pumpOnSkipButton(tester, canvas: canvas, chapters: _longStrip);
        await _press(tester, LogicalKeyboardKey.arrowLeft);
        expect(_focusLabel(), 'ChapterFocus11');
        rig.player.setPosition(const Duration(seconds: 61));
        await tester.pumpAndSettle();
        expect(_focusLabel(), 'ChapterFocus11');
        await _press(tester, LogicalKeyboardKey.arrowRight);
        expect(_focusLabel(), _skipLabel);
        await _press(tester, LogicalKeyboardKey.select);
        expect(_focusLabel(), 'ChapterFocus1');
      });

      testWidgets('leaving the button returns to an open queue strip', (tester) async {
        final rig = await pumpTvPlayer(
          tester,
          kind: MediaKind.episode,
          position: const Duration(seconds: 30),
          visible: true,
          canvas: canvas,
        );
        Provider.of<PlaybackStateProvider>(
          tester.element(find.byType(PlexVideoControls)),
          listen: false,
        ).setPlaybackFromLocalQueue(
          LocalPlayQueue(
            id: 'q',
            backendId: 'plex',
            currentIndex: 0,
            items: [
              for (final id in ['1', '2'])
                MediaItem(id: id, backend: MediaBackend.plex, kind: MediaKind.episode, title: 'Aflevering $id'),
            ],
          ),
        );
        await tester.pump();
        (tester.state(find.byType(DesktopVideoControls)) as dynamic).showContentStrip(preferQueueTab: true);
        await tester.pumpAndSettle();
        expect(_focusLabel(), 'QueueFocus0');
        (tester.state(find.byType(PlexVideoControls)) as dynamic).debugApplyPlaybackExtras(
          PlaybackExtras(chapters: const [], markers: _intro),
        );
        await tester.pumpAndSettle();
        for (var i = 0; i < 2 && _focusLabel() != _skipLabel; i++) {
          await _press(tester, LogicalKeyboardKey.arrowRight);
        }
        expect(_focusLabel(), _skipLabel);

        await _press(tester, LogicalKeyboardKey.arrowLeft);
        expect(_focusLabel(), 'QueueFocus1');
        await _press(tester, LogicalKeyboardKey.arrowLeft);
        expect(_focusLabel(), 'QueueFocus0');
        expect(rig.chrome.contentStripVisible, isTrue);
      });

      testWidgets('the button sits beside the strip, and clear of the timeline without it', (tester) async {
        final longTitle = List.filled(20, 'Lange titel').join(' ');
        final rig = await _pumpOnSkipButton(tester, canvas: canvas, title: longTitle);
        final strip = tester.getRect(find.byType(ContentStrip));
        final beside = tester.getRect(find.byType(SkipMarkerButton));
        expect(beside.left, greaterThan(strip.right));
        expect(tester.widget<ContentStrip>(find.byType(ContentStrip)).clipToViewport, isTrue);
        expect(tester.widget<PlayerCornerPrompt>(find.byType(PlayerCornerPrompt)).limitWidth, isTrue);
        // The HIG's 60 pt title-safe band, in this canvas' own pixels.
        expect(canvas.height - beside.bottom, closeTo(60 * canvas.height / 1080, 1));

        await _press(tester, LogicalKeyboardKey.escape);
        final skip = tester.getRect(find.byType(SkipMarkerButton));
        final timeline = tester.getRect(find.byType(VideoTimelineBar));
        expect(timeline.top - skip.bottom, closeTo(10, 0.5), reason: 'the same gap on both TVs');
        expect(
          tester.getRect(find.text(longTitle)).right,
          lessThan(skip.left),
          reason: 'the title keeps the lane free',
        );
        rig.chrome.cancelAutoHide();
      });

      testWidgets('Back on the button closes the strip and lands on the bar', (tester) async {
        final rig = await _pumpOnSkipButton(tester, canvas: canvas);
        await _press(tester, LogicalKeyboardKey.escape);
        expect(rig.chrome.contentStripVisible, isFalse);
        expect(rig.chrome.controlsVisible, isTrue);
        expect(_focusLabel(), 'PlayPause');
        rig.chrome.cancelAutoHide();
      });

      testWidgets('Back after leaving the button closes the strip, then the bar', (tester) async {
        final rig = await _pumpOnSkipButton(tester, canvas: canvas);
        await _press(tester, LogicalKeyboardKey.arrowLeft);
        await _press(tester, LogicalKeyboardKey.escape);
        expect(rig.chrome.contentStripVisible, isFalse);
        expect(_focusLabel(), 'PlayPause');
        await _press(tester, LogicalKeyboardKey.escape);
        expect(rig.chrome.controlsVisible, isFalse);
        expect(_focusLabel(), _rootLabel, reason: 'the root handles the remote while the bar is hidden');
      });
    });
  }
}
