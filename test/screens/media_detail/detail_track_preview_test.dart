/// The tech table on the iPhone detail page shows the tracks playback will
/// start with: the player's own cascade over the same layers (DEC-140).
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_file_info.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_source_info.dart';
import 'package:pleya/media/pleya_profile_language_preferences.dart';
import 'package:pleya/media/track_language_choice.dart';
import 'package:pleya/services/pleya_profile_language_preference_store.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/services/storage_service.dart';
import 'package:pleya/services/track_preference_store.dart';
import 'package:pleya/utils/external_ids.dart';
import 'package:pleya/screens/media_detail/detail_track_preview.dart';

import '../../test_helpers/prefs.dart';

final _film = MediaItem(id: 'film1', backend: MediaBackend.plex, kind: MediaKind.movie);

// Server default: English audio, no subtitles.
final _info = MediaFileInfo(
  audioTracks: [
    MediaAudioTrack(id: 1, languageCode: 'eng', selected: true),
    MediaAudioTrack(id: 2, languageCode: 'nld', selected: false),
  ],
  subtitleTracks: [
    MediaSubtitleTrack(id: 3, languageCode: 'eng', selected: false, forced: false),
    MediaSubtitleTrack(id: 4, languageCode: 'nld', selected: false, forced: false),
  ],
);

Future<void> _profile({String? audio, String? subtitle, bool remember = false}) =>
    PleyaProfileLanguagePreferenceStore.write(
      PleyaProfileLanguagePreferences(audioLanguage: audio, subtitleLanguage: subtitle, rememberPerSeries: remember),
    );

void main() {
  setUp(() async {
    resetSharedPreferencesForTest();
    await (await StorageService.getInstance()).clearActiveProfileId();
    await (await SettingsService.getInstance()).write(
      SettingsService.trackLanguagePreferences,
      const <String, TrackLanguageChoice>{},
    );
    await (await SettingsService.getInstance()).write(
      SettingsService.pleyaProfileLanguagePreferences,
      const <String, PleyaProfileLanguagePreferences>{},
    );
  });

  test('no layers: the server default, subtitles off', () async {
    await _profile();
    final r = await resolveDetailTracks(_film, _info);
    expect((r.audioId, r.subtitleId), (1, null));
  });

  test('profile nld beats the server default eng, as in the player', () async {
    await _profile(audio: 'nld', subtitle: 'nld');
    final r = await resolveDetailTracks(_film, _info);
    expect((r.audioId, r.subtitleId), (2, 4));
  });

  test('remember off, profile eng: a pick of nld does not change what plays', () async {
    await _profile(audio: 'eng', subtitle: 'eng');
    final r = await resolveDetailTracks(
      _film,
      _info,
      audioPick: detailPlayerAudioTrack(_info.audioTracks[1]),
      subtitlePick: detailPlayerSubtitleTrack(_info.subtitleTracks[1]),
    );
    expect((r.audioId, r.subtitleId), (1, 3));
  });

  test('remember on: the stored pick is the series layer and wins', () async {
    await _profile(audio: 'eng', subtitle: 'eng', remember: true);
    await TrackPreferenceStore.saveAudio(_film, language: 'nld');
    await TrackPreferenceStore.saveSubtitle(_film, language: 'nld');
    final r = await resolveDetailTracks(_film, _info);
    expect((r.audioId, r.subtitleId), (2, 4));
  });

  test('no profile language: the pick plays', () async {
    await _profile();
    final r = await resolveDetailTracks(
      _film,
      _info,
      audioPick: detailPlayerAudioTrack(_info.audioTracks[1]),
      subtitlePick: detailPlayerSubtitleTrack(_info.subtitleTracks[1]),
    );
    expect((r.audioId, r.subtitleId), (2, 4));
  });

  test('profile subtitle deu missing from the file: off, whatever the pick', () async {
    await _profile(subtitle: 'deu');
    final r = await resolveDetailTracks(_film, _info, subtitlePick: detailPlayerSubtitleTrack(_info.subtitleTracks[1]));
    expect(r.subtitleId, isNull);
  });

  test('een keuze op de andere kopie van de serie staat ook in de tabel, via de nummers van de serie', () async {
    await _profile(audio: 'eng', remember: true);
    const numbers = ExternalIds(tmdb: 95396);
    final elders = MediaItem(
      id: 'a1',
      backend: MediaBackend.jellyfin,
      kind: MediaKind.episode,
      serverId: 'jf',
      grandparentId: 'serie-daar',
    );
    final hier = MediaItem(
      id: 'b1',
      backend: MediaBackend.plex,
      kind: MediaKind.episode,
      serverId: 'plex',
      grandparentId: 'serie-hier',
    );
    await TrackPreferenceStore.saveAudio(elders, language: 'nld', seriesIds: numbers);

    expect((await resolveDetailTracks(hier, _info, seriesIds: numbers)).audioId, 2);
    expect(
      (await resolveDetailTracks(hier, _info)).audioId,
      1,
      reason: 'zonder nummers blijft de keuze op haar server',
    );
  });

  test('de keuzes op de detailpagina gaan ook onder de nummers van de serie', () {
    final source = File('lib/screens/media_detail/audio_selector.dart').readAsStringSync();
    // De tabel, een audiokeuze en een ondertitelkeuze (aan of uit).
    expect('seriesIds: _detailSeriesIdsOf(target)'.allMatches(source), hasLength(3));
    // Beide keuzes zeggen erbij of de server de keuze zelf bewaart.
    expect('keepsOwn: _detailServerKeepsChoice(target)'.allMatches(source), hasLength(2));
    expect(source, isNot(contains('TrackPreferenceStore.save')));
    // De tabel wacht niet op de nummers: eerst tonen, daarna bijwerken.
    final load = source.substring(source.indexOf('final numbers = _fetchDetailSeriesIds('));
    final shown = load.indexOf('await _showDetailTracksPlaybackStartsWith(described, fileInfo);');
    expect(shown, isNonNegative);
    expect(shown, lessThan(load.indexOf('numbers.then(')));
    expect(load.substring(0, load.indexOf('numbers.then(')), isNot(contains('await numbers')));
    expect(source, isNot(contains('await _detailSeriesIdsOf')));
    expect(source, isNot(contains('TrackPreferenceStore.saveAudio(target, language: language, title: track.title);')));
  });

  // Een server die de keuze zelf bewaart krijgt van de detailpagina alleen het
  // gekozen veld, net als in de speler: de audiotaal blijft die van de server.
  group('kiezen op de detailpagina van een Pleya Server', () {
    const numbers = ExternalIds(tmdb: 95396, tvdb: 371980);
    final onPlex = MediaItem(
      id: 'e1',
      backend: MediaBackend.plex,
      kind: MediaKind.episode,
      serverId: 'plex',
      grandparentId: '4021',
      grandparentGuid: 'plex://show/5d9c08254eefaa001f5daa1e',
    );
    final onPleya = MediaItem(
      id: 'e2',
      backend: MediaBackend.pleyaServer,
      kind: MediaKind.episode,
      serverId: 'pleya',
      grandparentId: 'show-uuid',
    );

    test('een ondertitel kiezen neemt de audiotaal van de andere kopie niet mee', () async {
      await _profile(remember: true);
      await rememberDetailAudio(
        onPlex,
        MediaAudioTrack(id: 2, languageCode: 'nld', selected: false),
        seriesIds: numbers,
      );
      await Future<void>.delayed(const Duration(milliseconds: 3));
      await rememberDetailSubtitle(
        onPleya,
        MediaSubtitleTrack(id: 3, languageCode: 'eng', selected: false, forced: false),
        seriesIds: numbers,
        keepsOwn: true,
      );
      final own = await TrackPreferenceStore.read(onPleya);
      expect((own?.hasAudio, own?.subtitleLanguage), (false, 'eng'));
      // De serie zelf houdt beide keuzes, en het blijft een rij.
      final shared = await TrackPreferenceStore.read(onPlex, seriesIds: numbers);
      expect((shared?.audioLanguage, shared?.subtitleLanguage), ('nld', 'eng'));
      expect(await TrackPreferenceStore.readAllForActiveScope(), hasLength(1));
    });

    test('ondertitels uit op een gewone server bewaart de hele keuze, zoals voorheen', () async {
      await _profile(remember: true);
      await rememberDetailAudio(
        onPlex,
        MediaAudioTrack(id: 2, languageCode: 'nld', selected: false),
        seriesIds: numbers,
      );
      await rememberDetailSubtitle(onPlex, null, seriesIds: numbers);
      final own = await TrackPreferenceStore.read(onPlex);
      expect((own?.audioLanguage, own?.subtitlesOff), ('nld', true));
    });
  });
}
