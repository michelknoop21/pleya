/// The iPhone player's one panel for subtitles, audio and quality (I8, A-10,
/// choice 5 of the December 2026 design round), driven through the real
/// player controls.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:pleya/automation/automation_ids.dart';
import 'package:pleya/automation/automation_node.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_source_info.dart';
import 'package:pleya/media/media_version.dart';
import 'package:pleya/models/transcode_quality_preset.dart';
import 'package:pleya/mpv/mpv.dart';
import 'package:pleya/services/pip_service.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/utils/app_logger.dart';
import 'package:pleya/widgets/overlay_sheet.dart';
import 'package:pleya/widgets/video_controls/models/track_controls_state.dart';
import 'package:pleya/widgets/video_controls/sheets/phone_panel_widgets.dart';
import 'package:pleya/widgets/video_controls/sheets/phone_sync_bar.dart';
import 'package:pleya/widgets/video_controls/sheets/phone_tracks_panel.dart';
import 'package:pleya/widgets/video_controls/sheets/track_sheet.dart';
import 'package:pleya/widgets/video_controls/sheets/video_settings_sheet.dart';

import 'phone_player_harness.dart';

const _audio = [
  AudioTrack(id: 'a1', title: 'Main', language: 'eng', codec: 'eac3', channels: 6),
  AudioTrack(id: 'a2', title: 'Commentary', language: 'eng', codec: 'aac', channels: 2),
];
const _subtitles = [
  SubtitleTrack(id: 's1', title: 'Full', language: 'eng', codec: 'subrip'),
  SubtitleTrack(id: 's2', title: 'Signs', language: 'nld', codec: 'subrip'),
];

PhonePlayer _player({bool playing = false, TrackSelection? selection}) => PhonePlayer(
  playing: playing,
  tracks: const Tracks(audio: _audio, subtitle: _subtitles),
  selection: selection ?? TrackSelection(audio: _audio[0], subtitle: _subtitles[0]),
);

const _versions = [MediaVersion(id: 'v1', name: '1080p'), MediaVersion(id: 'v2', name: '4K')];

final _serverSource = PhoneSource(
  transcoding: true,
  versions: _versions,
  serverAudio: true,
  audio: [
    MediaAudioTrack(id: 11, title: 'Main', selected: true),
    MediaAudioTrack(id: 12, title: 'Commentary', selected: false),
  ],
  audioId: 11,
  serverSubtitles: true,
  subtitles: [
    MediaSubtitleTrack(id: 21, title: 'Full', selected: true, forced: false),
    MediaSubtitleTrack(id: 22, title: 'Signs', selected: false, forced: false),
  ],
  subtitleId: 21,
);

Finder _node(String id, [String? instance]) =>
    find.byWidgetPredicate((w) => w is AutomationNode && w.id == id && (instance == null || w.instance == instance));
Finder _choice(String instance) => _node(AutomationIds.playerSourceChoice, instance);
Finder _row(String instance) => _node(AutomationIds.playerPanelRow, instance);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await _settle(tester);
}

Future<void> _openPanel(WidgetTester tester, [PhoneTracksTab? tab]) async {
  await _tap(tester, _node(AutomationIds.playerTracksButton));
  if (tab != null) await _tap(tester, _node(AutomationIds.playerPanelTab, tab.name));
}

void playerTest(String name, Future<void> Function(WidgetTester tester) body) {
  testWidgets(name, (tester) async {
    await body(tester);
    await endPhonePlayer(tester);
  });
}

void main() {
  setUpPhonePlayerEnvironment();

  group('who gets the panel', () {
    playerTest('an iPhone opens the panel on its subtitles tab', (tester) async {
      await pumpPhonePlayer(tester, player: _player());
      await _openPanel(tester);
      expect(find.byType(PhoneTracksPanel), findsOneWidget);
      expect(find.byType(TrackSheet), findsNothing);
      for (final label in ['Subtitles', 'Audio', 'Quality']) {
        expect(find.descendant(of: find.byType(PhonePanelTabBar), matching: find.text(label)), findsOneWidget);
      }
      expect(_choice('subtitle.0'), findsOneWidget);
    });

    for (final (name, platform, size) in [
      ('an Android phone', TargetPlatform.android, const Size(393, 852)),
      ('an iPad', TargetPlatform.iOS, const Size(1024, 1366)),
    ]) {
      playerTest('$name keeps the track sheet', (tester) async {
        await pumpPhonePlayer(tester, player: _player(), platform: platform, size: size);
        await _openPanel(tester);
        expect(find.byType(TrackSheet), findsOneWidget);
        expect(find.byType(PhoneTracksPanel), findsNothing);
      });
    }
  });

  // The Android phone still has the sheets the iPhone had. The same tap must
  // leave the same trace of player calls and stored choices on both.
  group('a choice does what the old sheets did', () {
    Future<List<String>> trace(
      WidgetTester tester, {
      required TargetPlatform platform,
      required String text,
      PhoneTracksTab tab = PhoneTracksTab.subtitles,
      PhoneSource source = const PhoneSource(),
      TrackSelection? selection,
      bool longPress = false,
    }) async {
      // Server audio is only offered when the player itself has one track.
      final onlyServerAudio = tab == PhoneTracksTab.audio && source.serverAudio;
      final rig = await pumpPhonePlayer(
        tester,
        player: onlyServerAudio ? PhonePlayer(tracks: Tracks(audio: [_audio[0]])) : _player(selection: selection),
        source: source,
        platform: platform,
      );
      final iPhone = platform == TargetPlatform.iOS;
      if (!iPhone && tab == PhoneTracksTab.quality) {
        await _tap(tester, _node(AutomationIds.playerSettingsButton));
        await _tap(tester, _node(AutomationIds.playerSettingsQuality));
      } else {
        await _openPanel(tester, iPhone ? tab : null);
      }
      rig.log.clear();
      final target = find.textContaining(text).last;
      if (longPress) {
        await tester.ensureVisible(target);
        await tester.longPress(target);
        await _settle(tester);
      } else {
        await _tap(tester, target);
      }
      final result = [...rig.log, 'open=${find.byType(iPhone ? PhoneTracksPanel : TrackSheet).evaluate().isNotEmpty}'];
      await endPhonePlayer(tester);
      return result;
    }

    final secondary = TrackSelection(audio: _audio[0], subtitle: _subtitles[0], secondarySubtitle: _subtitles[1]);
    final cases =
        <
          String,
          ({String text, PhoneTracksTab tab, PhoneSource source, TrackSelection? sel, bool long, List<String> want})
        >{
          'player audio': (
            text: 'Commentary',
            tab: PhoneTracksTab.audio,
            source: const PhoneSource(),
            sel: null,
            long: false,
            want: ['audio=a2', 'onAudio=a2', 'open=false'],
          ),
          'player subtitle': (
            text: 'Signs',
            tab: PhoneTracksTab.subtitles,
            source: const PhoneSource(),
            sel: null,
            long: false,
            want: ['subtitle=s2', 'onSubtitle=s2', 'open=false'],
          ),
          'subtitle off, with a second track': (
            text: 'Off',
            tab: PhoneTracksTab.subtitles,
            source: const PhoneSource(),
            sel: secondary,
            long: false,
            want: ['secondary=no', 'onSecondary=no', 'subtitle=no', 'onSubtitle=no', 'open=false'],
          ),
          'second subtitle': (
            text: 'Signs',
            tab: PhoneTracksTab.subtitles,
            source: const PhoneSource(),
            sel: null,
            long: true,
            want: ['secondary=s2', 'onSecondary=s2', 'open=true'],
          ),
          'server audio': (
            text: 'Commentary',
            tab: PhoneTracksTab.audio,
            source: _serverSource,
            sel: null,
            long: false,
            want: ['source=(null, null, 12, null)', 'open=false'],
          ),
          'server subtitle': (
            text: 'Signs',
            tab: PhoneTracksTab.subtitles,
            source: _serverSource,
            sel: null,
            long: false,
            want: ['source=(null, null, null, 22)', 'open=false'],
          ),
          'server subtitle off': (
            text: 'Off',
            tab: PhoneTracksTab.subtitles,
            source: _serverSource,
            sel: null,
            long: false,
            want: ['source=(null, null, null, 0)', 'open=false'],
          ),
          'quality': (
            text: '720p',
            tab: PhoneTracksTab.quality,
            source: _serverSource,
            sel: null,
            long: false,
            want: ['source=(null, ', 'open=false'],
          ),
          'version': (
            text: '4K',
            tab: PhoneTracksTab.quality,
            source: _serverSource,
            sel: null,
            long: false,
            want: ['source=(1, null, null, null)', 'open=false'],
          ),
        };
    for (final MapEntry(key: name, value: c) in cases.entries) {
      playerTest(name, (tester) async {
        Future<List<String>> run(TargetPlatform platform) => trace(
          tester,
          platform: platform,
          text: c.text,
          tab: c.tab,
          source: c.source,
          selection: c.sel,
          longPress: c.long,
        );
        final panel = await run(TargetPlatform.iOS);
        expect(panel.length, c.want.length, reason: '$panel');
        for (final (i, want) in c.want.indexed) {
          expect(panel[i], startsWith(want));
        }
        expect(panel, await run(TargetPlatform.android));
      });
    }
  });

  group('every backend and offline', () {
    for (final backend in MediaBackend.values) {
      playerTest('${backend.name} plays its own tracks and quality list', (tester) async {
        await pumpPhonePlayer(
          tester,
          player: _player(),
          source: PhoneSource(backend: backend, transcoding: backend != MediaBackend.local),
        );
        await _openPanel(tester);
        expect(_choice('subtitle.off'), findsOneWidget);
        expect(_choice('subtitle.1'), findsOneWidget);
        await _tap(tester, _node(AutomationIds.playerPanelTab, 'audio'));
        expect(_choice('audio.1'), findsOneWidget);
        await _tap(tester, _node(AutomationIds.playerPanelTab, 'quality'));
        expect(
          _choice('quality.${TranscodeQualityPreset.p720_4mbps.name}'),
          backend == MediaBackend.local ? findsNothing : findsOneWidget,
        );
        expect(_choice('quality.original'), findsOneWidget);
      });
    }

    playerTest('offline shows the file as it is, even when the server could convert', (tester) async {
      await pumpPhonePlayer(
        tester,
        player: _player(),
        source: PhoneSource(offline: true, transcoding: true, versions: _versions),
      );
      await _openPanel(tester, PhoneTracksTab.quality);
      expect(_choice('quality.original'), findsOneWidget);
      expect(find.text('This source only plays in original quality'), findsOneWidget);
      expect(find.byType(PhonePanelRow), findsOneWidget);
    });
  });

  group('states', () {
    playerTest('no subtitles says so, and leaves out size and delay', (tester) async {
      await pumpPhonePlayer(
        tester,
        player: PhonePlayer(tracks: const Tracks(audio: _audio)),
      );
      await _openPanel(tester, PhoneTracksTab.subtitles);
      expect(find.text('No subtitles available'), findsOneWidget);
      expect(_row('subtitle_text_size'), findsNothing);
      expect(_choice('subtitle.off'), findsNothing);
    });

    playerTest('one audio track shows as playing and stores nothing', (tester) async {
      final rig = await pumpPhonePlayer(
        tester,
        player: PhonePlayer(tracks: Tracks(audio: [_audio[0]])),
      );
      await _openPanel(tester, PhoneTracksTab.audio);
      rig.log.clear();
      expect(tester.widget<PhonePanelRow>(find.byType(PhonePanelRow).first).selected, isTrue);
      await tester.tap(_choice('audio.0'));
      await _settle(tester);
      expect(rig.log, isEmpty);
      expect(find.byType(PhoneTracksPanel), findsOneWidget);
    });

    // The old sheet listed audio from two tracks on, so a single one was never
    // a choice that could store a preference.
    playerTest('the old sheet did not offer a single audio track either', (tester) async {
      await pumpPhonePlayer(
        tester,
        player: PhonePlayer(
          tracks: Tracks(audio: [_audio[0]], subtitle: _subtitles),
        ),
        platform: TargetPlatform.android,
      );
      await _openPanel(tester);
      expect(find.byType(TrackSheet), findsOneWidget);
      expect(find.textContaining('Main'), findsNothing);
      expect(find.textContaining('Signs'), findsOneWidget);
    });

    playerTest('while a source loads the track lists wait instead of showing the old tracks', (tester) async {
      final rig = await pumpPhonePlayer(tester, player: _player(), source: _serverSource, firstFrame: false);
      rig.chrome.show();
      await _settle(tester);
      await _openPanel(tester);
      for (final tab in [PhoneTracksTab.audio, PhoneTracksTab.subtitles]) {
        await _tap(tester, _node(AutomationIds.playerPanelTab, tab.name));
        expect(find.text('Loading tracks'), findsOneWidget, reason: tab.name);
        expect(_node(AutomationIds.playerSourceChoice), findsNothing, reason: tab.name);
      }
      rig.hasFirstFrame.value = true;
      await _settle(tester);
      expect(find.text('Loading tracks'), findsNothing);
      expect(_choice('subtitle.0'), findsOneWidget);
    });

    // A source that never reaches its first frame is why someone picks a lower
    // quality, so that list never waits. The old sheet never did either.
    for (final (name, text, want) in [
      ('quality', '720p 4', 'source=(null, p720_4mbps, null, null)'),
      ('version', '4K', 'source=(1, null, null, null)'),
    ]) {
      playerTest('before the first frame a $name can be chosen, as in the old sheet', (tester) async {
        for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
          for (final viaSettings in [if (platform == TargetPlatform.iOS) false, true]) {
            final rig = await pumpPhonePlayer(
              tester,
              player: _player(),
              source: _serverSource,
              firstFrame: false,
              platform: platform,
            );
            if (viaSettings) {
              await _tap(tester, _node(AutomationIds.playerSettingsButton));
              await _tap(tester, _node(AutomationIds.playerSettingsQuality));
            } else {
              await _openPanel(tester, PhoneTracksTab.quality);
            }
            expect(find.text('Loading tracks'), findsNothing);
            rig.log.clear();
            await _tap(tester, find.textContaining(text).last);
            expect(rig.log, [want], reason: '$platform, via settings: $viaSettings');
            await endPhonePlayer(tester);
          }
        }
      });
    }

    playerTest('a live channel makes no claim about its quality', (tester) async {
      await pumpPhonePlayer(tester, player: _player(), source: const PhoneSource(live: true));
      await _openPanel(tester, PhoneTracksTab.quality);
      expect(_choice('quality.original'), findsOneWidget);
      expect(find.text('This source only plays in original quality'), findsNothing);
    });

    playerTest('the labelling of the subtitle tracks is logged for diagnosis', (tester) async {
      const odd = SubtitleTrack(id: 'log-me', title: 'Diagnose', language: 'eng');
      await pumpPhonePlayer(
        tester,
        player: PhonePlayer(
          tracks: const Tracks(audio: _audio, subtitle: [odd]),
        ),
      );
      MemoryLogOutput.clearLogs();
      await _openPanel(tester);
      expect(MemoryLogOutput.getLogs().where((entry) => entry.message.contains('log-me/eng/Diagnose')), hasLength(1));
    });

    for (final what in ['panel', 'delay bar']) {
      playerTest('picture in picture closes the $what, so it cannot come back stale', (tester) async {
        final pip = PipService().isPipActive;
        addTearDown(() => pip.value = false);
        final rig = await pumpPhonePlayer(tester, player: _player(playing: true), source: _serverSource);
        await _openPanel(tester);
        if (what == 'delay bar') await _tap(tester, _row('subtitle_sync'));
        pip.value = true;
        await _settle(tester);
        rig.source.value = const PhoneSource();
        await _settle(tester);
        pip.value = false;
        await _settle(tester);
        expect(find.byType(PhoneTracksPanel), findsNothing);
        expect(find.byType(PhoneSyncBar), findsNothing);
        rig.chrome.show();
        await _settle(tester);
        await _openPanel(tester, PhoneTracksTab.quality);
        expect(_choice('quality.original'), findsOneWidget);
        expect(_choice('quality.p720_4mbps'), findsNothing);
        await tester.tapAt(const Offset(190, 120));
        await _settle(tester);
        await tester.pump(const Duration(seconds: 20));
        expect(rig.chrome.controlsVisible, isFalse, reason: 'the hold is released');
      });
    }

    for (final label in ['Quality', 'Audio Delay', 'Subtitle Delay']) {
      playerTest('picture in picture closes the settings sheet; opened again, $label works', (tester) async {
        final pip = PipService().isPipActive;
        addTearDown(() => pip.value = false);
        final rig = await pumpPhonePlayer(tester, player: _player(), source: _serverSource);
        await _tap(tester, _node(AutomationIds.playerSettingsButton));
        expect(find.byType(VideoSettingsSheet), findsOneWidget);
        pip.value = true;
        await _settle(tester);
        pip.value = false;
        await _settle(tester);
        expect(find.byType(VideoSettingsSheet), findsNothing);
        rig.chrome.show();
        await _settle(tester);
        await _tap(tester, _node(AutomationIds.playerSettingsButton));
        final row = label == 'Quality' ? _node(AutomationIds.playerSettingsQuality) : find.text(label);
        await tester.scrollUntilVisible(row, 120, scrollable: find.byType(Scrollable).last);
        await _tap(tester, row);
        expect(find.byType(label == 'Quality' ? PhoneTracksPanel : PhoneSyncBar), findsOneWidget);
      });
    }

    playerTest('picture in picture leaves a sheet that took over, and a dialog, alone', (tester) async {
      final pip = PipService().isPipActive;
      addTearDown(() => pip.value = false);
      await pumpPhonePlayer(tester, player: _player(), source: _serverSource);
      await _tap(tester, _node(AutomationIds.playerSettingsButton));
      final inSheet = tester.element(find.byType(VideoSettingsSheet));
      final host = OverlaySheetController.of(inSheet);
      final navigator = Navigator.of(inSheet);
      unawaited(host.show<void>(builder: (_) => const SizedBox(height: 200, child: Text('another sheet'))));
      await _settle(tester);
      unawaited(navigator.push(DialogRoute<void>(context: navigator.context, builder: (_) => const Text('a dialog'))));
      await _settle(tester);
      pip.value = true;
      await _settle(tester);
      expect(find.text('another sheet'), findsOneWidget);
      expect(find.text('a dialog'), findsOneWidget);
    });

    // The route of the Verify scenario on a slow simulator: the controls are
    // gone again before the next step.
    playerTest('after the controls hid, a tap on the film brings the way to the delay bar back', (tester) async {
      final rig = await pumpPhonePlayer(tester, player: _player(), size: const Size(874, 402));
      await _openPanel(tester);
      await tester.tapAt(const Offset(40, 40));
      await _settle(tester);
      await tester.pump(const Duration(seconds: 7));
      expect(rig.chrome.controlsVisible, isFalse);
      await tester.tapAt(const Offset(250, 110));
      await _settle(tester);
      expect(rig.chrome.controlsVisible, isTrue);
      await _openPanel(tester);
      await _tap(tester, _row('subtitle_sync'));
      AutomationNode bar() => tester.widget(_node(AutomationIds.playerSyncBar));
      expect(bar().state!(), {'track': 'subtitles', 'offset_ms': 0});
      await _tap(tester, _node(AutomationIds.playerSyncBarIncrease));
      expect(bar().state!(), {'track': 'subtitles', 'offset_ms': 100});
    });

    playerTest('new tracks and a new source reach the open panel', (tester) async {
      final rig = await pumpPhonePlayer(tester, player: _player());
      await _openPanel(tester);
      rig.player.setTracks(
        const Tracks(
          audio: _audio,
          subtitle: [SubtitleTrack(id: 'n1', title: 'Next episode')],
        ),
        const TrackSelection(),
      );
      await _settle(tester);
      expect(find.textContaining('Next episode'), findsOneWidget);
      rig.source.value = _serverSource;
      await _settle(tester);
      rig.log.clear();
      await _tap(tester, _choice('subtitle.1'));
      expect(rig.log, ['source=(null, null, null, 22)']);
    });

    playerTest('the chosen row is in view in a long list', (tester) async {
      final many = [for (var i = 0; i < 40; i++) SubtitleTrack(id: 'm$i', title: 'Track $i')];
      await pumpPhonePlayer(
        tester,
        player: PhonePlayer(
          tracks: Tracks(audio: _audio, subtitle: many),
          selection: TrackSelection(audio: _audio[0], subtitle: many[30]),
        ),
      );
      await _openPanel(tester);
      final row = tester.getRect(_choice('subtitle.30'));
      final panel = tester.getRect(find.byType(PhoneTracksPanel));
      expect(row.top, greaterThan(panel.top + kPhonePanelTabHeight));
      expect(row.bottom, lessThan(panel.bottom));
    });
  });

  group('the fade at the edge of a long list', () {
    PhonePanelEdgeFadeState fade(WidgetTester tester) => tester.state(find.byType(PhonePanelEdgeFade));

    playerTest('shows while there is more, is gone at the end and lets taps through', (tester) async {
      final many = [for (var i = 0; i < 40; i++) SubtitleTrack(id: 'm$i', title: 'Track $i')];
      final rig = await pumpPhonePlayer(
        tester,
        player: PhonePlayer(
          tracks: Tracks(audio: _audio, subtitle: many),
          selection: TrackSelection(audio: _audio[0], subtitle: SubtitleTrack.off),
        ),
      );
      await _openPanel(tester);
      expect(fade(tester).top, 0);
      expect(fade(tester).bottom, PhonePanelEdgeFade.extent);
      final scrollable = tester.state<ScrollableState>(
        find.descendant(of: find.byType(PhonePanelEdgeFade), matching: find.byType(Scrollable)),
      );
      scrollable.position.jumpTo(200);
      await tester.pump();
      expect(fade(tester).top, PhonePanelEdgeFade.extent);
      scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
      await tester.pump();
      expect(fade(tester).bottom, 0);
      scrollable.position.jumpTo(0);
      await tester.pump();
      rig.log.clear();
      final area = tester.getRect(find.byType(PhonePanelEdgeFade));
      await tester.tapAt(Offset(area.center.dx, area.bottom - 4));
      await _settle(tester);
      expect(rig.log.where((l) => l.startsWith('onSubtitle=m')), hasLength(1));
    });

    playerTest('is absent on a list that fits', (tester) async {
      await pumpPhonePlayer(tester, player: _player());
      await _openPanel(tester);
      expect(fade(tester).top, 0);
      expect(fade(tester).bottom, 0);
    });
  });

  group('size and delay', () {
    playerTest('a text size is stored, reaches the player and keeps the list open', (tester) async {
      final rig = await pumpPhonePlayer(tester, player: _player());
      await _openPanel(tester);
      await _tap(tester, _row('subtitle_text_size'));
      rig.log.clear();
      await _tap(tester, _row('subtitle_text_size.48'));
      expect(rig.log, ['sub-font-size=48']);
      expect(SettingsService.instance.read(SettingsService.subtitleFontSize), 48);
      expect(
        tester
            .widget<PhonePanelRow>(
              find.byWidgetPredicate((w) => w is PhonePanelRow && w.automationInstance == 'subtitle_text_size.48'),
            )
            .selected,
        isTrue,
      );
    });

    for (final (tab, row, property) in [
      (PhoneTracksTab.subtitles, 'subtitle_sync', 'sub-delay'),
      (PhoneTracksTab.audio, 'audio_sync', 'audio-delay'),
    ]) {
      playerTest('$property opens a bar that fits a 375 wide iPhone and stores the step', (tester) async {
        final rig = await pumpPhonePlayer(tester, player: _player(playing: true), size: const Size(375, 667));
        await _openPanel(tester, tab);
        await _tap(tester, _row(row));
        expect(find.byType(PhoneTracksPanel), findsNothing);
        final bar = tester.getRect(find.byType(PhoneSyncBar));
        expect(bar.left, greaterThanOrEqualTo(0));
        expect(bar.right, lessThanOrEqualTo(375));
        for (final button
            in find.descendant(of: find.byType(PhoneSyncBar), matching: find.byType(IconButton)).evaluate()) {
          final size = tester.getSize(find.byWidget(button.widget));
          expect(size.shortestSide, greaterThanOrEqualTo(44));
        }
        rig.log.clear();
        await tester.tap(find.bySemanticsLabel(RegExp('100ms|100 ms|100')).last);
        await _settle(tester);
        expect(rig.log.where((l) => l.startsWith(property)), hasLength(1));
        final stored = SettingsService.instance.read(
          property == 'sub-delay' ? SettingsService.subtitleSyncOffset : SettingsService.audioSyncOffset,
        );
        expect(stored, 100);
        await tester.pump(const Duration(seconds: 20));
        expect(rig.chrome.controlsVisible, isTrue);
      });
    }
  });

  group('how a delay is written', () {
    for (final (offset, want) in [
      (0, '0\u00A0ms'),
      (100, '+100\u00A0ms'),
      (-100, '-100\u00A0ms'),
      (15000, '+15.0\u00A0s'),
    ]) {
      playerTest('$offset reads the same on the panel, in settings and on the bar', (tester) async {
        final handle = tester.ensureSemantics();
        await SettingsService.instance.write(SettingsService.subtitleSyncOffset, offset);
        await pumpPhonePlayer(tester, player: _player());
        await _tap(tester, _node(AutomationIds.playerSettingsButton));
        await tester.scrollUntilVisible(find.text('Subtitle Delay'), 120, scrollable: find.byType(Scrollable).last);
        expect(
          find.descendant(
            of: find.ancestor(of: find.text('Subtitle Delay'), matching: find.byType(ListTile)),
            matching: find.text(want),
          ),
          findsOneWidget,
        );
        await tester.tapAt(const Offset(190, 70));
        await _settle(tester);
        await _openPanel(tester);
        expect(find.descendant(of: _row('subtitle_sync'), matching: find.text(want)), findsOneWidget);
        await _tap(tester, _row('subtitle_sync'));
        final bar = find.byType(PhoneSyncBar);
        expect(find.descendant(of: bar, matching: find.text(want)), findsOneWidget);
        expect(find.descendant(of: bar, matching: find.text('Subtitle Delay')), findsOneWidget);
        expect(find.semantics.byValue(want), findsOne);
        handle.dispose();
      });
    }

    playerTest('Dutch calls both delays a delay', (tester) async {
      await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.nl));
      expect(t.videoSettings.audioSync, 'Audiovertraging');
      expect(t.videoSettings.subtitleSync, 'Ondertitelvertraging');
    });

    // The row that opens the bar and the title of the bar use the same word.
    playerTest('in every language the bar is named after the row', (tester) async {
      const stems = {
        AppLocale.bg: 'забавяне',
        AppLocale.da: 'forsinkelse',
        AppLocale.de: 'verzögerung',
        AppLocale.en: 'delay',
        AppLocale.es: 'retraso',
        AppLocale.fr: 'décalage',
        AppLocale.it: 'ritardo',
        AppLocale.ja: '遅延',
        AppLocale.ko: '지연',
        AppLocale.nb: 'forsinkelse',
        AppLocale.nl: 'vertraging',
        AppLocale.pl: 'opóźnienie',
        AppLocale.pt: 'atraso',
        AppLocale.ru: 'задержка',
        AppLocale.sv: 'fördröjning',
        AppLocale.zh: '延迟',
      };
      for (final locale in AppLocale.values) {
        await tester.runAsync(() => LocaleSettings.setLocale(locale));
        final stem = stems[locale]!;
        expect(t.videoControls.tracksPanel.delay.toLowerCase(), contains(stem), reason: '$locale');
        expect(t.videoSettings.audioSync.toLowerCase(), contains(stem), reason: '$locale');
        expect(t.videoSettings.subtitleSync.toLowerCase(), contains(stem), reason: '$locale');
      }
    });
  });

  // Android keeps the one-row bar. Its title is what gives way, never a button.
  group('the one-row delay bar on an Android phone', () {
    for (final width in [320.0, 360.0, 412.0]) {
      playerTest('fits ${width.toInt()} in every language', (tester) async {
        for (final locale in AppLocale.values) {
          await tester.runAsync(() => LocaleSettings.setLocale(locale));
          for (final audio in [true, false]) {
            final rig = await pumpPhonePlayer(
              tester,
              player: _player(),
              platform: TargetPlatform.android,
              size: Size(width, 740),
            );
            // The player's own button row is too wide here, with or without a bar.
            tester.takeException();
            await _tap(tester, _node(AutomationIds.playerSettingsButton));
            final title = audio ? t.videoSettings.audioSync : t.videoSettings.subtitleSync;
            await tester.scrollUntilVisible(find.text(title), 120, scrollable: find.byType(Scrollable).last);
            await _tap(tester, find.text(title));
            expect(find.byType(VideoSettingsSheet), findsNothing);
            expect(tester.takeException(), isNull, reason: '$locale');
            final icons = [
              Symbols.remove_rounded,
              Symbols.add_rounded,
              Symbols.restart_alt_rounded,
              Symbols.close_rounded,
            ].map((icon) => tester.getRect(find.byIcon(icon).last)).toList();
            for (var i = 1; i < icons.length; i++) {
              expect(icons[i].left, greaterThanOrEqualTo(icons[i - 1].right), reason: '$locale');
            }
            expect(icons.last.right, lessThanOrEqualTo(width));
            rig.log.clear();
            await tester.tap(find.byIcon(Symbols.add_rounded).last);
            await _settle(tester);
            expect(rig.log.last, '${audio ? 'audio' : 'sub'}-delay=0.1', reason: '$locale');
            await tester.tap(find.byIcon(Symbols.remove_rounded).last);
            await _settle(tester);
            expect(rig.log.last, '${audio ? 'audio' : 'sub'}-delay=0.0', reason: '$locale');
            // Squeezed flat, the slider painted over the minus button.
            for (final slider in find.byType(Slider).evaluate()) {
              expect(slider.size!.width, greaterThanOrEqualTo(48), reason: '$locale');
            }
            await SettingsService.instance.write(SettingsService.audioSyncOffset, 0);
            await SettingsService.instance.write(SettingsService.subtitleSyncOffset, 0);
            await endPhonePlayer(tester);
          }
        }
      });
    }
  });

  group('the settings sheet', () {
    playerTest('its quality row opens the panel on the quality tab', (tester) async {
      await pumpPhonePlayer(tester, player: _player(), source: _serverSource);
      await _tap(tester, _node(AutomationIds.playerSettingsButton));
      await _tap(tester, _node(AutomationIds.playerSettingsQuality));
      expect(find.byType(PhoneTracksPanel), findsOneWidget);
      expect(_choice('quality.original'), findsOneWidget);
    });

    playerTest('a long version name leaves room for the title', (tester) async {
      await pumpPhonePlayer(
        tester,
        player: _player(),
        size: const Size(375, 667),
        source: const PhoneSource(
          transcoding: true,
          versions: [
            MediaVersion(id: 'l1', videoResolution: '4k', videoCodec: 'hevc', bitrate: 52000, container: 'mkv'),
            MediaVersion(id: 'l2', videoResolution: '1080', videoCodec: 'h264', bitrate: 9000, container: 'mp4'),
          ],
        ),
      );
      await _tap(tester, _node(AutomationIds.playerSettingsButton));
      expect(tester.getSize(_node(AutomationIds.playerSettingsQuality)).height, lessThan(80));
    });

    playerTest('keeps speed, sleep timer and both delays', (tester) async {
      final rig = await pumpPhonePlayer(tester, player: _player(), source: _serverSource);
      await _tap(tester, _node(AutomationIds.playerSettingsButton));
      for (final label in [
        t.videoSettings.playbackSpeed,
        t.videoSettings.sleepTimer,
        t.videoSettings.audioSync,
        t.videoSettings.subtitleSync,
      ]) {
        await tester.scrollUntilVisible(find.text(label), 120, scrollable: find.byType(Scrollable).last);
        expect(find.text(label), findsOneWidget);
      }
      await _tap(tester, find.text(t.videoSettings.subtitleSync));
      expect(find.byType(PhoneSyncBar), findsOneWidget);
      // The bar from here holds the controls just like the one from the panel.
      rig.chrome.setPlaying(false);
      rig.chrome.setPlaying(true);
      await tester.pump(const Duration(seconds: 20));
      expect(rig.chrome.controlsVisible, isTrue);
    });
  });

  group('the search row', () {
    for (final supported in [true, false]) {
      playerTest(supported ? 'shows where the server can search' : 'is absent where it cannot', (tester) async {
        // Nothing to size or delay yet: the search row stands alone.
        final player = PhonePlayer();
        addTearDown(player.dispose);
        final state = ValueNotifier(
          TrackControlsState(ratingKey: '1', serverId: 'server', subtitleSearchSupported: supported),
        );
        addTearDown(state.dispose);
        await tester.pumpWidget(
          MaterialApp(
            theme: monoTheme(dark: true),
            home: OverlaySheetHost(
              child: Material(
                child: PhoneTracksPanel(
                  player: player,
                  state: state,
                  initialTab: PhoneTracksTab.subtitles,
                  onOpenAudioSync: () {},
                  onOpenSubtitleSync: () {},
                ),
              ),
            ),
          ),
        );
        expect(_row('subtitle.search'), supported ? findsOneWidget : findsNothing);
        expect(_row('subtitle_text_size'), findsNothing);
        expect(_row('subtitle_sync'), findsNothing);
      });
    }
  });

  group('playback and controls', () {
    playerTest('opening and closing does not pause, and the controls stay while it is open', (tester) async {
      final rig = await pumpPhonePlayer(tester, player: _player(playing: true));
      rig.log.clear();
      await _openPanel(tester);
      // The events that restart the hide timer during a reload.
      rig.chrome.setPlaying(false);
      rig.chrome.setPlaying(true);
      await tester.pump(const Duration(seconds: 20));
      expect(rig.chrome.controlsVisible, isTrue);
      await tester.tapAt(const Offset(190, 120));
      await _settle(tester);
      expect(find.byType(PhoneTracksPanel), findsNothing);
      expect(rig.log, isEmpty);
      await tester.pump(const Duration(seconds: 20));
      expect(rig.chrome.controlsVisible, isFalse);
    });
  });

  group('accessibility', () {
    playerTest('the VoiceOver escape gesture closes the panel', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpPhonePlayer(tester, player: _player());
      await _openPanel(tester);
      final panel = find.semantics.byPredicate((node) => node.getSemanticsData().hasAction(SemanticsAction.dismiss));
      final node = panel.evaluate().where((n) => n.label == 'Audio, subtitles and quality').single;
      node.owner!.performAction(node.id, SemanticsAction.dismiss);
      await _settle(tester);
      expect(find.byType(PhoneTracksPanel), findsNothing);
      handle.dispose();
    });

    playerTest('at 200% the three tab words are the same size', (tester) async {
      await pumpPhonePlayer(tester, player: _player(), size: const Size(375, 667), textScale: 2);
      // The player's own time label, see the layout tests.
      tester.takeException();
      await _openPanel(tester);
      final heights = {
        for (final label in ['Subtitles', 'Audio', 'Quality'])
          tester.getSize(find.descendant(of: find.byType(PhonePanelTabBar), matching: find.text(label))).height,
      };
      expect(heights, hasLength(1));
      expect(heights.single, greaterThan(15 * 1.2), reason: 'still larger than at 100%');
    });

    playerTest('tabs and rows say what they are and which one is chosen', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpPhonePlayer(tester, player: _player());
      expect(find.bySemanticsLabel('Audio, subtitles and quality'), findsOneWidget);
      await _openPanel(tester);
      expect(
        tester.getSemantics(find.descendant(of: find.byType(PhonePanelTabBar), matching: find.text('Subtitles'))),
        isSemantics(label: 'Subtitles', isButton: true, isSelected: true, hasTapAction: true),
      );
      expect(
        tester.getSemantics(find.descendant(of: find.byType(PhonePanelTabBar), matching: find.text('Audio'))),
        isSemantics(label: 'Audio', isButton: true, isSelected: false, hasTapAction: true),
      );
      expect(
        tester.getSemantics(_choice('subtitle.0')),
        isSemantics(isButton: true, isSelected: true, hasTapAction: true),
      );
      expect(
        tester.getSemantics(_choice('subtitle.off')),
        isSemantics(label: 'Off', isButton: true, isSelected: false, hasTapAction: true),
      );
      handle.dispose();
    });
  });

  group('layout', () {
    final long = [
      for (var i = 0; i < 12; i++)
        SubtitleTrack(
          id: 'l$i',
          title: 'Nederlands voor doven en slechthorenden met regisseurscommentaar $i',
          language: 'nld',
          codec: 'hdmv_pgs_subtitle',
        ),
    ];
    for (final size in const [
      Size(375, 667),
      Size(393, 852),
      Size(430, 932),
      Size(667, 375),
      Size(852, 393),
      Size(932, 430),
    ]) {
      for (final scale in const [1.0, 2.0]) {
        playerTest('${size.width.toInt()}x${size.height.toInt()} at ${scale}x has no overflow and 44pt targets', (
          tester,
        ) async {
          await pumpPhonePlayer(
            tester,
            player: PhonePlayer(
              tracks: Tracks(audio: _audio, subtitle: long),
              selection: TrackSelection(audio: _audio[0], subtitle: long[1]),
            ),
            source: PhoneSource(transcoding: true, versions: _versions),
            size: size,
            textScale: scale,
          );
          // The time label under the bar overflows by itself at 200% in
          // portrait; this test is about the panel.
          tester.takeException();
          await _openPanel(tester);
          final view = Offset.zero & size;
          for (final tab in PhoneTracksTab.values) {
            await _tap(tester, _node(AutomationIds.playerPanelTab, tab.name));
            expect(tester.takeException(), isNull);
            final targets = [
              for (final type in [PhonePanelRow, InkWell])
                ...find.descendant(of: find.byType(PhoneTracksPanel), matching: find.byType(type)).evaluate(),
            ];
            expect(targets, isNotEmpty);
            for (final element in targets) {
              final rect = tester.getRect(find.byWidget(element.widget));
              expect(rect.height, greaterThanOrEqualTo(44));
              expect(rect.left, greaterThanOrEqualTo(view.left));
              expect(rect.right, lessThanOrEqualTo(view.right));
            }
          }
          final panel = tester.getRect(find.byType(PhoneTracksPanel));
          // Clear of the Dynamic Island and the home indicator.
          final landscape = size.width > size.height;
          expect(panel.top, greaterThanOrEqualTo(landscape ? 0 : (size.height < 700 ? 20 : 59)));
          expect(panel.bottom, lessThanOrEqualTo(size.height));
        });
      }
    }
  });
}
