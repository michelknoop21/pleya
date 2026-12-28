/// Een wissel via de bronlijst (de server levert de sporen, zoals bij
/// transcoderen) hoort net zo onthouden te worden als een wissel in het
/// geluidsmenu van de speler. Jellyfin sloeg hem over: alleen Plex en Pleya
/// Server kwamen bij het onthouden uit.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_source_info.dart';
import 'package:pleya/media/track_language_choice.dart';
import 'package:pleya/mpv/mpv.dart';
import 'package:pleya/mpv/player/player_stream_controllers.dart';
import 'package:pleya/screens/video_player_screen.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/services/storage_service.dart';
import 'package:pleya/services/track_manager.dart';
import 'package:pleya/services/track_preference_store.dart';

import '../../test_helpers/prefs.dart';

class _FakePlayer with PlayerStreamControllersMixin implements Player {
  @override
  PlayerState get state => const PlayerState();
  late final PlayerStreams _streams = createStreams();
  @override
  PlayerStreams get streams => _streams;
  @override
  bool get disposed => false;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

MediaItem _jellyfinEpisode(String id) =>
    MediaItem(id: id, backend: MediaBackend.jellyfin, kind: MediaKind.episode, serverId: 'jf', grandparentId: 'serie');

TrackManager _manager(MediaItem item) => TrackManager(
  player: _FakePlayer(),
  isActive: () => true,
  metadata: item,
  getProfileSettings: () => null,
  waitForProfileSettings: () async {},
);

void main() {
  setUp(() async {
    resetSharedPreferencesForTest();
    TrackPreferenceStore.resetForTesting();
    final previous = TrackPreferenceStore.deviceNameProvider;
    TrackPreferenceStore.deviceNameProvider = () async => 'Fixture';
    addTearDown(() => TrackPreferenceStore.deviceNameProvider = previous);
    await (await StorageService.getInstance()).clearActiveProfileId();
    await (await SettingsService.getInstance()).write(
      SettingsService.trackLanguagePreferences,
      const <String, TrackLanguageChoice>{},
    );
  });

  test('elke bron behalve Plex onthoudt een wissel via de bronlijst', () {
    final source = File('lib/screens/video_player/parts/episode_navigation.dart').readAsStringSync();
    final start = source.indexOf('Future<void> _switchPlaybackSource(');
    final body = source.substring(start, source.indexOf('Future<bool> _reloadMediaInPlace(', start));
    final remember = body.indexOf(
      'if (_currentMetadata.backend != MediaBackend.plex && (isAudioChange || isSubtitleChange)) {',
    );
    expect(remember, isNonNegative, reason: 'Jellyfin valt buiten een voorwaarde die alleen Pleya Server noemt');
    expect(remember, lessThan(body.indexOf('await _reloadMediaInPlace(')), reason: 'onthouden voor de herlaad');

    final rememberStart = source.indexOf('Future<void> _rememberSwitchedSourceLanguages({');
    final rememberBody = source.substring(rememberStart, start);
    expect(rememberBody, contains('if (item.backend != MediaBackend.plex) {'));
    expect(rememberBody, contains('await rememberSourceSwitchThroughManager('));
  });

  test('een Jellyfin-wissel naar Nederlands geldt voor de volgende aflevering', () async {
    final manager = _manager(_jellyfinEpisode('e1'));
    addTearDown(manager.dispose);
    await rememberSourceSwitchThroughManager(
      manager,
      audioTracks: [
        MediaAudioTrack(id: 1, languageCode: 'eng', selected: true),
        MediaAudioTrack(id: 2, languageCode: 'dut', selected: false),
      ],
      subtitleTracks: const [],
      audioStreamId: 2,
    );

    expect(manager.sessionIntent?.audioLanguage, 'dut', reason: 'de volgende aflevering in dezelfde speler');
    expect((await TrackPreferenceStore.read(_jellyfinEpisode('e2')))?.audioLanguage, 'dut');
  });

  test('een spoor dat niet in de lijst staat verandert niets', () async {
    final manager = _manager(_jellyfinEpisode('e1'));
    addTearDown(manager.dispose);
    await rememberSourceSwitchThroughManager(
      manager,
      audioTracks: [MediaAudioTrack(id: 1, languageCode: 'eng', selected: true)],
      subtitleTracks: const [],
      audioStreamId: 9,
    );
    expect(manager.sessionIntent, isNull);
    expect(await TrackPreferenceStore.read(_jellyfinEpisode('e2')), isNull);
  });
}
