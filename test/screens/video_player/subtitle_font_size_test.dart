import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/mpv/mpv.dart';
import 'package:pleya/screens/video_player_screen.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/widgets/video_controls/tv_info_panel/tv_audio_subtitle_tabs.dart';

import '../../test_helpers/prefs.dart';

void main() {
  setUp(() async {
    resetSharedPreferencesForTest();
    await SettingsService.getInstance();
  });

  test('a changed size reaches a running player on mpv and on the native layer', () async {
    final settings = SettingsService.instance;
    await settings.write(SettingsService.subtitleFontSize, 24);
    final player = _RecordingPlayer();

    await applySubtitleFontSize(player, settings);

    expect(player.writes.map((w) => '${w.key}=${w.value}'), ['sub-font-size=24']);
    expect(player.nativeFontSizes, [24.0]);
  });

  test('the Apple TV panel can go below Small', () {
    expect(kTvPanelSubtitleSizes.first, lessThan(30));
    expect(kTvPanelSubtitleSizes, containsAllInOrder([30, 38, 48, 60]));
    expect(TvSubtitlesTab.nearestTextSize(18), kTvPanelSubtitleSizes.first);
    expect(TvSubtitlesTab.nearestTextSize(38), 38);
  });
}

class _RecordingPlayer implements Player {
  final writes = <MapEntry<String, String>>[];
  final nativeFontSizes = <double>[];

  @override
  Future<void> setProperty(String name, String value) async {
    writes.add(MapEntry(name, value));
  }

  @override
  Future<void> setSubtitleStyle({
    required double fontSize,
    required String textColor,
    required double borderSize,
    required String borderColor,
    required String bgColor,
    required int bgOpacity,
    int subtitlePosition = 100,
    bool bold = false,
    bool italic = false,
  }) async {
    nativeFontSizes.add(fontSize);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
