import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/mpv/player/platform/player_android.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/services/subtitle_override_coordinator.dart';

import '../test_helpers/prefs.dart';

/// What mpv returns in `sub-ass-extradata` for text FFmpeg converted to ASS.
const _convertedHeader =
    '[Script Info]\r\nPlayResX: 384\r\nPlayResY: 288\r\n\r\n[V4+ Styles]\r\n'
    'Style: Default,Arial,16,&Hffffff,&Hffffff,&H0,&H0,0,0,0,0,100,100,0,0,1,1,0,2,10,10,10,1\r\n';

const _authoredHeader =
    '[Script Info]\r\nPlayResX: 1920\r\nPlayResY: 1080\r\n\r\n[V4+ Styles]\r\n'
    'Style: Default,Open Sans,72,&Hffffff,&Hffffff,&H0,&H0,0,0,0,0,100,100,0,0,1,3,0,2,10,10,40,1\r\n';

/// AN-5: the coordinator reads the ASS header from the player. ExoPlayer has
/// none, but after the native switch to mpv the header is there and has to
/// come through, or converted text keeps its fixed size.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.pleya/exo_player');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<MethodCall> calls;
  late String header;

  setUp(() async {
    resetSharedPreferencesForTest();
    SettingsService.resetForTesting();
    await SettingsService.getInstance();
    calls = [];
    header = _convertedHeader;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'initialize') return true;
      if (call.method == 'getProperty') return header;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  });

  List<Object?> overrides() => [
    for (final call in calls)
      if (call.method == 'setMpvProperty' && (call.arguments as Map)['name'] == 'sub-ass-override')
        (call.arguments as Map)['value'],
  ];

  Future<PlayerAndroid> start() async {
    final player = PlayerAndroid();
    addTearDown(player.dispose);
    final coordinator = SubtitleOverrideCoordinator(player: player, configuredOverride: 'no', layerScaled: false);
    addTearDown(coordinator.dispose);
    return player;
  }

  Future<void> selectAss(PlayerAndroid player) async {
    player.handlePropertyChange('track-list', [
      {'type': 'sub', 'id': '1', 'codec': 'ass', 'selected': true},
    ]);
    player.handlePlayerEvent('playback-restart', null);
    await pumpEventQueue();
  }

  test('converted text follows the chosen size after the switch to mpv', () async {
    final player = await start();
    player.handlePlayerEvent('backend-switched', null);
    await selectAss(player);
    expect(overrides(), ['force']);
  });

  test('ASS with its own styling is left alone after the switch', () async {
    header = _authoredHeader;
    final player = await start();
    player.handlePlayerEvent('backend-switched', null);
    await selectAss(player);
    expect(overrides(), isEmpty);
  });

  test('ExoPlayer itself is not asked for an mpv property', () async {
    final player = await start();
    await selectAss(player);
    expect(calls.where((c) => c.method == 'getProperty'), isEmpty);
    expect(overrides(), isEmpty);
  });
}
