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
import 'package:pleya/widgets/video_controls/player_chrome_controller.dart';
import 'package:pleya/widgets/video_controls/video_controls.dart';
import 'package:pleya/widgets/video_controls/widgets/content_strip.dart';
import 'package:pleya/widgets/video_controls/widgets/skip_marker_button.dart';
import 'package:provider/provider.dart';

import 'tv_player_harness.dart';

/// Places in the TV player where the remote went dead and only Back still
/// worked, although the picture gave no reason for it (DEC-230, addition).
const _skipLabel = 'SkipMarkerButton';

String? _focusLabel() => FocusManager.instance.primaryFocus?.debugLabel;

List<MediaChapter> _chapters(int count) => [
  for (var i = 0; i < count; i++) MediaChapter(id: i, startTimeOffset: i * 60000, title: 'Hoofdstuk ${i + 1}'),
];
final _intro = [MediaMarker(id: 1, type: 'intro', startTimeOffset: 0, endTimeOffset: 90000)];

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

void _offer(WidgetTester tester, {List<MediaChapter> chapters = const [], List<MediaMarker> markers = const []}) =>
    (tester.state(find.byType(PlexVideoControls)) as dynamic).debugApplyPlaybackExtras(
      PlaybackExtras(chapters: chapters, markers: markers),
    );

Future<void> _openStrip(WidgetTester tester, {bool queue = false}) async {
  await tester.pump();
  (tester.state(find.byType(DesktopVideoControls)) as dynamic).showContentStrip(preferQueueTab: queue);
  await tester.pumpAndSettle();
}

/// The focused item is where the viewer can see it.
void _expectFocusInStrip(WidgetTester tester) {
  final focus = FocusManager.instance.primaryFocus!;
  final strip = tester.getRect(find.byType(ContentStrip));
  expect(strip.contains(focus.rect.center), isTrue, reason: '${focus.debugLabel} at ${focus.rect} in $strip');
}

void main() {
  for (final (tv, appleTv, canvas) in [('Apple TV', true, appleTvCanvas), ('Android TV', false, androidTvCanvas)]) {
    group('the remote never goes dead, $tv', () {
      setUpTvPlayerEnvironment(appleTv: appleTv);

      Future<TvPlayerRig> pump(WidgetTester tester, {bool playing = false, StillWatchingCard? stillWatching}) =>
          pumpTvPlayer(
            tester,
            kind: MediaKind.episode,
            position: const Duration(seconds: 30),
            visible: true,
            playing: playing,
            canvas: canvas,
            stillWatching: stillWatching,
          );

      for (final playing in [false, true]) {
        for (final exit in [
          LogicalKeyboardKey.arrowLeft,
          LogicalKeyboardKey.arrowUp,
          LogicalKeyboardKey.arrowRight,
          LogicalKeyboardKey.arrowDown,
        ]) {
          testWidgets('PLR-SKIPBAR: ${exit.keyLabel} from Skip Intro returns to the bar, playing=$playing', (
            tester,
          ) async {
            final rig = await pump(tester, playing: playing);
            _offer(tester, markers: _intro);
            rig.chrome.show(focusTarget: PlayerChromeFocusTarget.playPause);
            await tester.pumpAndSettle();
            await _press(tester, LogicalKeyboardKey.arrowUp);
            expect(_focusLabel(), 'Timeline');
            await _press(tester, LogicalKeyboardKey.arrowUp);
            expect(_focusLabel(), _skipLabel);

            await _press(tester, exit);
            expect(_focusLabel(), 'PlayPause');
            await _press(tester, LogicalKeyboardKey.arrowRight);
            expect(_focusLabel(), 'SkipForward');
            await _press(tester, LogicalKeyboardKey.arrowLeft);
            expect(_focusLabel(), 'PlayPause');
            await _press(tester, LogicalKeyboardKey.arrowUp);
            await _press(tester, LogicalKeyboardKey.arrowUp);
            expect(_focusLabel(), _skipLabel, reason: 'the button stays reachable');
            await _press(tester, exit);
            await _press(tester, LogicalKeyboardKey.select);
            expect(rig.player.commandLog.last, playing ? 'pause' : 'play');
            expect(rig.player.commandLog.where((c) => c.startsWith('seek')), isEmpty);

            await _press(tester, LogicalKeyboardKey.escape);
            expect(rig.chrome.controlsVisible, isFalse);
            rig.chrome.cancelAutoHide();
          });
        }
      }

      testWidgets('PLR-SKIPBAR: OK on Skip Intro skips and lands on the bar', (tester) async {
        final rig = await pump(tester);
        _offer(tester, markers: _intro);
        rig.chrome.show(focusTarget: PlayerChromeFocusTarget.timeline);
        await tester.pumpAndSettle();
        await _press(tester, LogicalKeyboardKey.arrowUp);
        expect(_focusLabel(), _skipLabel);
        await _press(tester, LogicalKeyboardKey.select);
        expect(rig.player.commandLog, contains('seek:90000'));
        expect(find.byType(SkipMarkerButton), findsNothing);
        expect(_focusLabel(), 'PlayPause');
        rig.chrome.cancelAutoHide();
      });

      testWidgets('PLR-STRIPSCROLL: a chapter boundary leaves the viewer on the chapter they browse', (tester) async {
        final rig = await pump(tester);
        _offer(tester, chapters: _chapters(12));
        await _openStrip(tester);
        for (var i = 0; i < 9; i++) {
          await _press(tester, LogicalKeyboardKey.arrowRight);
        }
        expect(_focusLabel(), 'ChapterFocus9');
        for (final seconds in [61, 121, 181]) {
          rig.player.setPosition(Duration(seconds: seconds));
          await tester.pumpAndSettle();
          expect(_focusLabel(), 'ChapterFocus9');
          _expectFocusInStrip(tester);
        }
        await _press(tester, LogicalKeyboardKey.arrowLeft);
        expect(_focusLabel(), 'ChapterFocus8');
        await _press(tester, LogicalKeyboardKey.select);
        expect(rig.player.commandLog, contains('seek:480000'));
        expect(_focusLabel(), 'ChapterFocus8');
        await _press(tester, LogicalKeyboardKey.arrowUp);
        expect(rig.chrome.contentStripVisible, isFalse);
        expect(_focusLabel(), 'PlayPause');
        rig.chrome.cancelAutoHide();
      });

      testWidgets('PLR-STRIPSCROLL: reopened, the strip stands on the chapter that plays', (tester) async {
        final rig = await pump(tester);
        _offer(tester, chapters: _chapters(12));
        await _openStrip(tester);
        for (var i = 0; i < 9; i++) {
          await _press(tester, LogicalKeyboardKey.arrowRight);
        }
        rig.player.setPosition(const Duration(seconds: 61));
        await tester.pumpAndSettle();
        await _press(tester, LogicalKeyboardKey.arrowUp);
        await _press(tester, LogicalKeyboardKey.arrowDown);
        expect(_focusLabel(), 'ChapterFocus1');
        _expectFocusInStrip(tester);
        rig.chrome.cancelAutoHide();
      });

      testWidgets('PLR-STRIPSCROLL: the queue moving on leaves the viewer on the item they browse', (tester) async {
        await pump(tester);
        final items = [
          for (var i = 0; i < 12; i++)
            MediaItem(id: '$i', backend: MediaBackend.plex, kind: MediaKind.episode, title: 'Aflevering $i'),
        ];
        final queue = Provider.of<PlaybackStateProvider>(tester.element(find.byType(PlexVideoControls)), listen: false);
        queue.setPlaybackFromLocalQueue(LocalPlayQueue(id: 'q', backendId: 'plex', currentIndex: 0, items: items));
        await _openStrip(tester, queue: true);
        for (var i = 0; i < 9; i++) {
          await _press(tester, LogicalKeyboardKey.arrowRight);
        }
        expect(_focusLabel(), 'QueueFocus9');
        queue.setCurrentItem(queue.loadedItems[1]);
        await tester.pumpAndSettle();
        expect(_focusLabel(), 'QueueFocus9');
        _expectFocusInStrip(tester);
      });

      testWidgets('PLR-STILLSTRIP: the still-watching card is reachable after the strip closes', (tester) async {
        final card = StillWatchingCard();
        addTearDown(card.dispose);
        final rig = await pump(tester, stillWatching: card);
        _offer(tester, chapters: _chapters(12));
        await _openStrip(tester);
        card.visible.value = true;
        await tester.pumpAndSettle();
        expect(_focusLabel(), 'ChapterFocus0', reason: 'an open strip keeps its focus');

        await _press(tester, LogicalKeyboardKey.arrowUp);
        expect(rig.chrome.contentStripVisible, isFalse);
        final seen = <String?>[_focusLabel()];
        for (var i = 0; i < 3 && _focusLabel() != 'StillWatchingContinue'; i++) {
          await _press(tester, LogicalKeyboardKey.arrowUp);
          seen.add(_focusLabel());
        }
        expect(seen, ['PlayPause', 'Timeline', 'StillWatchingContinue']);
        await _press(tester, LogicalKeyboardKey.select);
        expect(card.resumed, 1);
        // The card arms the hide timer again when it goes.
        await tester.pumpWidget(const SizedBox.shrink());
        rig.chrome.cancelAutoHide();
      });

      for (final (left, landing) in [(0, 'PlayPause'), (5, 'ChapterFocus0')]) {
        testWidgets('PLR-STRIPSWAP: another episode with $left chapters keeps the remote alive', (tester) async {
          final rig = await pump(tester);
          _offer(tester, chapters: _chapters(12));
          await _openStrip(tester);
          for (var i = 0; i < 9; i++) {
            await _press(tester, LogicalKeyboardKey.arrowRight);
          }
          expect(_focusLabel(), 'ChapterFocus9');
          _offer(tester, chapters: _chapters(left));
          await tester.pumpAndSettle();
          expect(_focusLabel(), landing);
          expect(rig.chrome.contentStripVisible, left > 0);
          await _press(tester, LogicalKeyboardKey.arrowRight);
          expect(_focusLabel(), left > 0 ? 'ChapterFocus1' : 'SkipForward');
          rig.chrome.cancelAutoHide();
        });
      }

      for (final first in [
        LogicalKeyboardKey.arrowLeft,
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.arrowUp,
        LogicalKeyboardKey.select,
      ]) {
        testWidgets('PLR-NOTIMELINE: ${first.keyLabel} opens a bar that answers, live TV without a buffer', (
          tester,
        ) async {
          final rig = await pumpTvPlayer(tester, canvas: canvas, isLive: true);
          await _press(tester, first);
          expect(rig.chrome.controlsVisible, isTrue);
          expect(_focusLabel(), 'PlayPause');
          await _press(tester, LogicalKeyboardKey.arrowUp);
          expect(_focusLabel(), 'PlayPause');
          await _press(tester, LogicalKeyboardKey.arrowRight);
          expect(_focusLabel(), 'TrackControl0');
          rig.chrome.cancelAutoHide();
        });

        testWidgets('PLR-NOTIMELINE: ${first.keyLabel} opens a bar that answers, guest without control', (
          tester,
        ) async {
          final rig = await pumpTvPlayer(tester, canvas: canvas, canControl: false);
          await _press(tester, first);
          expect(rig.chrome.controlsVisible, isTrue);
          expect(_focusLabel(), 'TrackControl0');
          await _press(tester, LogicalKeyboardKey.arrowUp);
          expect(_focusLabel(), 'TrackControl0');
          await _press(tester, LogicalKeyboardKey.arrowRight);
          expect(_focusLabel(), 'TrackControl1');
          rig.chrome.cancelAutoHide();
        });
      }

      LocalPlayQueue queueOf(int count) => LocalPlayQueue(
        id: 'q',
        backendId: 'plex',
        currentIndex: 0,
        items: [
          for (var i = 0; i < count; i++)
            MediaItem(id: '$i', backend: MediaBackend.plex, kind: MediaKind.episode, title: 'Aflevering $i'),
        ],
      );

      Iterable<String> moves(TvPlayerRig rig) => rig.player.commandLog.where((c) => !c.contains('='));

      for (final withQueue in [false, true]) {
        testWidgets('PLR-GUESTSTRIP: a guest without control starts nothing from the strip, queue=$withQueue', (
          tester,
        ) async {
          final rig = await pumpTvPlayer(tester, kind: MediaKind.episode, canvas: canvas, canControl: false);
          _offer(tester, chapters: _chapters(12));
          if (withQueue) {
            Provider.of<PlaybackStateProvider>(
              tester.element(find.byType(PlexVideoControls)),
              listen: false,
            ).setPlaybackFromLocalQueue(queueOf(3));
          }
          await tester.pumpAndSettle();
          // Down on the hidden bar: the queue on Apple TV, the info panel on Android TV.
          await _press(tester, LogicalKeyboardKey.arrowDown);
          expect(rig.chrome.contentStripVisible, isFalse);
          if (appleTv) {
            expect(rig.chrome.controlsVisible, isFalse);
          } else {
            await _press(tester, LogicalKeyboardKey.escape);
          }

          await _press(tester, LogicalKeyboardKey.arrowUp);
          expect(_focusLabel(), 'TrackControl0');
          await _press(tester, LogicalKeyboardKey.arrowDown);
          expect(rig.chrome.contentStripVisible, isFalse);
          expect(_focusLabel(), 'TrackControl0');
          // Neither may the buttons that open the same lists take their place.
          expect(find.byTooltip('Chapters'), findsNothing);
          expect(find.byTooltip('Queue'), findsNothing);
          await _press(tester, LogicalKeyboardKey.arrowRight);
          expect(_focusLabel(), 'TrackControl1', reason: 'audio and subtitles stay within reach');
          expect(moves(rig), isEmpty);
          rig.chrome.cancelAutoHide();
        });

        testWidgets('PLR-GUESTSTRIP: losing control closes the open strip, queue=$withQueue', (tester) async {
          final control = ValueNotifier(true);
          addTearDown(control.dispose);
          final rig = await pumpTvPlayer(
            tester,
            kind: MediaKind.episode,
            visible: true,
            canvas: canvas,
            control: control,
          );
          _offer(tester, chapters: _chapters(12));
          if (withQueue) {
            Provider.of<PlaybackStateProvider>(
              tester.element(find.byType(PlexVideoControls)),
              listen: false,
            ).setPlaybackFromLocalQueue(queueOf(3));
          }
          await _openStrip(tester, queue: withQueue);
          expect(_focusLabel(), startsWith(withQueue ? 'QueueFocus' : 'ChapterFocus'));

          control.value = false;
          await tester.pumpAndSettle();
          expect(rig.chrome.contentStripVisible, isFalse);
          expect(_focusLabel(), 'TrackControl0');
          await _press(tester, LogicalKeyboardKey.arrowDown);
          expect(rig.chrome.contentStripVisible, isFalse);
          expect(moves(rig), isEmpty);

          control.value = true;
          await tester.pumpAndSettle();
          await _press(tester, LogicalKeyboardKey.arrowDown);
          expect(rig.chrome.contentStripVisible, isTrue, reason: 'with control back the strip opens again');
          rig.chrome.cancelAutoHide();
        });
      }

      testWidgets('PLR-GUESTSTRIP: the strip closes and Skip Intro keeps its focus', (tester) async {
        final control = ValueNotifier(true);
        addTearDown(control.dispose);
        final rig = await pumpTvPlayer(
          tester,
          kind: MediaKind.episode,
          position: const Duration(seconds: 30),
          visible: true,
          canvas: canvas,
          control: control,
        );
        _offer(tester, chapters: _chapters(2));
        await _openStrip(tester);
        _offer(tester, chapters: _chapters(2), markers: _intro);
        await tester.pumpAndSettle();
        await _press(tester, LogicalKeyboardKey.arrowRight);
        await _press(tester, LogicalKeyboardKey.arrowRight);
        expect(_focusLabel(), _skipLabel);
        control.value = false;
        await tester.pumpAndSettle();
        expect(rig.chrome.contentStripVisible, isFalse);
        expect(_focusLabel(), _skipLabel);
        await _press(tester, LogicalKeyboardKey.arrowLeft);
        expect(_focusLabel(), 'TrackControl0');
        rig.chrome.cancelAutoHide();
      });

      testWidgets('PLR-STRIPSWAP: an episode without chapters or marker, with focus on Skip Intro', (tester) async {
        final rig = await pump(tester);
        _offer(tester, chapters: _chapters(2));
        await _openStrip(tester);
        _offer(tester, chapters: _chapters(2), markers: _intro);
        await tester.pumpAndSettle();
        await _press(tester, LogicalKeyboardKey.arrowRight);
        await _press(tester, LogicalKeyboardKey.arrowRight);
        expect(_focusLabel(), _skipLabel);
        _offer(tester);
        await tester.pumpAndSettle();
        expect(rig.chrome.contentStripVisible, isFalse);
        expect(_focusLabel(), 'PlayPause');
        await _press(tester, LogicalKeyboardKey.arrowRight);
        expect(_focusLabel(), 'SkipForward');
        await _press(tester, LogicalKeyboardKey.select);
        expect(moves(rig), isNotEmpty);
        rig.chrome.cancelAutoHide();
      });

      for (final (label, walk) in [
        ('PlayPause', <LogicalKeyboardKey>[]),
        ('SkipForward', [LogicalKeyboardKey.arrowRight]),
        ('Timeline', [LogicalKeyboardKey.arrowUp]),
      ]) {
        testWidgets('PLR-CONTROLLOST: on $label the remote survives losing and regaining control', (tester) async {
          final control = ValueNotifier(true);
          addTearDown(control.dispose);
          final rig = await pumpTvPlayer(tester, visible: true, canvas: canvas, control: control);
          rig.chrome.show(focusTarget: PlayerChromeFocusTarget.playPause);
          await tester.pumpAndSettle();
          for (final key in walk) {
            await _press(tester, key);
          }
          expect(_focusLabel(), label);

          control.value = false;
          await tester.pumpAndSettle();
          expect(_focusLabel(), 'TrackControl0');
          await _press(tester, LogicalKeyboardKey.arrowRight);
          expect(_focusLabel(), 'TrackControl1');

          control.value = true;
          await tester.pumpAndSettle();
          expect(_focusLabel(), 'TrackControl1', reason: 'getting control back does not move the remote');
          await _press(tester, LogicalKeyboardKey.arrowUp);
          expect(_focusLabel(), 'Timeline');
          await _press(tester, LogicalKeyboardKey.arrowDown);
          expect(_focusLabel(), 'PlayPause');
          await _press(tester, LogicalKeyboardKey.select);
          expect(rig.player.commandLog.last, 'play');
          rig.chrome.cancelAutoHide();
        });
      }

      testWidgets('PLR-NOTIMELINE: a guest without control reaches Skip Intro and comes back', (tester) async {
        final rig = await pumpTvPlayer(
          tester,
          kind: MediaKind.episode,
          position: const Duration(seconds: 30),
          visible: true,
          canvas: canvas,
          canControl: false,
        );
        _offer(tester, markers: _intro);
        rig.chrome.show(focusTarget: PlayerChromeFocusTarget.playPause);
        await tester.pumpAndSettle();
        expect(_focusLabel(), 'TrackControl0');
        await _press(tester, LogicalKeyboardKey.arrowUp);
        expect(_focusLabel(), _skipLabel);
        for (final exit in [LogicalKeyboardKey.arrowLeft, LogicalKeyboardKey.arrowDown]) {
          await _press(tester, exit);
          expect(_focusLabel(), 'TrackControl0');
          await _press(tester, LogicalKeyboardKey.arrowUp);
          expect(_focusLabel(), _skipLabel);
        }
        rig.chrome.cancelAutoHide();
      });
    });
  }
}
