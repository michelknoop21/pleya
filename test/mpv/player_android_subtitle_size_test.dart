import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/mpv/mpv.dart';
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

/// AN-5: the coordinator reads the ASS header from the player and writes the
/// override. On Android both ExoPlayer and its mpv fallback have to answer, or
/// converted text keeps its fixed size.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.pleya/exo_player');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<MethodCall> calls;
  late String? header;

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

  Future<PlayerAndroid> start({String configured = 'no'}) async {
    final player = PlayerAndroid();
    addTearDown(player.dispose);
    final coordinator = SubtitleOverrideCoordinator(player: player, configuredOverride: configured, layerScaled: false);
    addTearDown(coordinator.dispose);
    return player;
  }

  Future<void> selectAss(PlayerAndroid player, {String codec = 'ass'}) async {
    player.handlePropertyChange('track-list', [
      {'type': 'sub', 'id': '1', 'codec': codec, 'selected': true},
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

  group('ExoPlayer', () {
    // How Media3 names the codec of a parsed ASS track.
    const codec = 'text/x-ssa';

    test('converted text takes the chosen size', () async {
      await selectAss(await start(), codec: codec);
      expect(overrides(), ['force']);
    });

    test('own styling keeps its size, also after a size change', () async {
      header = _authoredHeader;
      final player = await start();
      await selectAss(player, codec: codec);
      await player.setProperty('sub-font-size', '60');
      await selectAss(player, codec: codec);
      expect(overrides(), isEmpty);
    });

    test('a chosen Force stays for own styling', () async {
      header = _authoredHeader;
      await selectAss(await start(configured: 'force'), codec: codec);
      expect(overrides(), isEmpty);
    });

    test('switching goes both ways', () async {
      final player = await start();
      await selectAss(player, codec: codec);
      header = _authoredHeader;
      await selectAss(player, codec: codec);
      header = _convertedHeader;
      await selectAss(player, codec: codec);
      expect(overrides(), ['force', 'no', 'force']);
    });

    test('an external file is judged once its header has loaded', () async {
      header = null;
      final player = await start();
      await selectAss(player, codec: codec);
      expect(overrides(), isEmpty);
      header = _convertedHeader;
      player.handlePropertyChange('track-list', [
        {'type': 'sub', 'id': '1', 'codec': codec, 'selected': true},
      ]);
      await pumpEventQueue();
      expect(overrides(), ['force']);
    });

    test('the next title is judged on its own', () async {
      final player = await start();
      await selectAss(player, codec: codec);
      header = _authoredHeader;
      await player.open(Media('https://example.test/b.mkv'));
      await selectAss(player, codec: codec);
      expect(overrides(), ['force', 'no']);
    });
  });
}
