/// DEC-XXX: de seriekeuze voor audio en ondertitels geldt ook voor de kopie van
/// dezelfde serie op een andere server, alleen bij een gelijk TMDB- of
/// TVDB-nummer. Melding 27 december 2026: Nederlands gekozen, de volgende
/// aflevering speelde via de andere server en stond weer op Engels.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/pleya_profile_language_preferences.dart';
import 'package:pleya/media/track_language_choice.dart';
import 'package:pleya/mpv/mpv.dart';
import 'package:pleya/mpv/player/player_stream_controllers.dart';
import 'package:pleya/services/pleya_profile_language_preference_store.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/services/storage_service.dart';
import 'package:pleya/services/track_manager.dart';
import 'package:pleya/services/track_preference_store.dart';
import 'package:pleya/utils/external_ids.dart';

import '../test_helpers/prefs.dart';

class _FakePlayer with PlayerStreamControllersMixin implements Player {
  _FakePlayer(Tracks tracks) : _state = PlayerState(tracks: tracks);
  final PlayerState _state;
  @override
  PlayerState get state => _state;
  late final PlayerStreams _streams = createStreams();
  @override
  PlayerStreams get streams => _streams;
  @override
  bool get disposed => false;
  final List<AudioTrack> selectedAudio = [];
  final List<SubtitleTrack> selectedSubtitle = [];
  @override
  Future<void> selectAudioTrack(AudioTrack t) async => selectedAudio.add(t);
  @override
  Future<void> selectSubtitleTrack(SubtitleTrack t) async => selectedSubtitle.add(t);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Dezelfde serie, twee keer: op Plex met een show-GUID en eigen ids, op Pleya
/// Server met andere ids en zonder GUID. Titel gelijk, zoals bij de melding.
MediaItem _plexEpisode(String id, {String show = '4021'}) => MediaItem(
  id: id,
  backend: MediaBackend.plex,
  kind: MediaKind.episode,
  serverId: 'plex',
  grandparentId: show,
  grandparentTitle: 'Een serie',
  grandparentGuid: 'plex://show/5d9c08254eefaa001f5daa1e',
);

MediaItem _pleyaEpisode(String id) => MediaItem(
  id: id,
  backend: MediaBackend.pleyaServer,
  kind: MediaKind.episode,
  serverId: 'pleya',
  grandparentId: 'show-uuid',
  grandparentTitle: 'Een serie',
);

const _numbers = ExternalIds(tmdb: 95396, tvdb: 371980);

TrackManager _manager(_FakePlayer player, MediaItem item, {ExternalIds? ids, String account = 'acct'}) {
  final pleya = item.backend == MediaBackend.pleyaServer;
  return TrackManager(
    player: player,
    isActive: () => true,
    metadata: item,
    serverAccountId: pleya ? account : null,
    getProfileSettings: () => null,
    waitForProfileSettings: () async {},
    readSeriesIds: (_) async => ids,
  );
}

_FakePlayer _player(String dutch) => _FakePlayer(
  Tracks(
    audio: [
      const AudioTrack(id: '1', language: 'eng', isDefault: true),
      AudioTrack(id: '2', language: dutch),
    ],
    subtitle: [
      const SubtitleTrack(id: 's1', language: 'eng'),
      SubtitleTrack(id: 's2', language: dutch),
    ],
  ),
);

/// Aflevering 1 staat op Engels (profieltaal), de kijker kiest Nederlands, en
/// aflevering 2 start in een nieuwe speler. Geeft de audiotaal van aflevering 2.
Future<String?> _nextEpisodeAudio(
  MediaItem first,
  String firstDutch,
  MediaItem second,
  String secondDutch, {
  ExternalIds? firstIds = _numbers,
  ExternalIds? secondIds = _numbers,
  String secondAccount = 'acct',
}) async {
  final one = _player(firstDutch);
  final m1 = _manager(one, first, ids: firstIds);
  await m1.applyTrackSelection();
  expect(one.selectedAudio.last.language, 'eng', reason: 'de profieltaal kiest eerst Engels');
  await m1.onAudioTrackChanged(AudioTrack(id: '2', language: firstDutch));
  m1.dispose();

  final two = _player(secondDutch);
  final m2 = _manager(two, second, ids: secondIds, account: secondAccount);
  await m2.applyTrackSelection();
  m2.dispose();
  return two.selectedAudio.last.language;
}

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
    PleyaProfileLanguagePreferenceStore.resetForTesting();
    await PleyaProfileLanguagePreferenceStore.write(
      const PleyaProfileLanguagePreferences(audioLanguage: 'en', seeded: true),
    );
  });

  group('dezelfde serie op twee servers deelt de keuze', () {
    test('gekozen op Plex, de volgende aflevering via Pleya Server', () async {
      expect(await _nextEpisodeAudio(_plexEpisode('e1'), 'dut', _pleyaEpisode('e2'), 'nl'), 'nl');
    });

    test('gekozen op Pleya Server, de volgende aflevering via Plex', () async {
      expect(await _nextEpisodeAudio(_pleyaEpisode('e1'), 'nl', _plexEpisode('e2'), 'dut'), 'dut');
    });

    test('een gelijk TVDB-nummer volstaat als het TMDB-nummer ontbreekt', () async {
      expect(
        await _nextEpisodeAudio(
          _plexEpisode('e1'),
          'dut',
          _pleyaEpisode('e2'),
          'nl',
          firstIds: const ExternalIds(tvdb: 371980),
          secondIds: const ExternalIds(tmdb: 1, tvdb: 371980),
        ),
        'nl',
      );
    });

    test('ondertitels reizen mee, ook "uit"', () async {
      await TrackPreferenceStore.saveSubtitle(_plexEpisode('e1'), off: true, seriesIds: _numbers);
      final choice = await TrackPreferenceStore.read(_pleyaEpisode('e2'), serverAccountId: 'acct', seriesIds: _numbers);
      expect(choice?.subtitlesOff, isTrue);
    });

    test('een ondertitel van de ene kopie overleeft een audiokeuze op de andere', () async {
      await TrackPreferenceStore.saveSubtitle(_plexEpisode('e1'), language: 'nld', seriesIds: _numbers);
      await TrackPreferenceStore.saveAudio(
        _pleyaEpisode('e2'),
        language: 'nl',
        serverAccountId: 'acct',
        seriesIds: _numbers,
      );
      final onPlex = await TrackPreferenceStore.read(_plexEpisode('e3'), seriesIds: _numbers);
      expect(onPlex?.audioLanguage, 'nl');
      expect(onPlex?.subtitleLanguage, 'nld');
    });

    test('de nieuwste keuze wint, ook van een oudere op de eigen server', () async {
      final settings = await SettingsService.getInstance();
      await TrackPreferenceStore.saveAudio(_plexEpisode('e1'), language: 'dut', seriesIds: _numbers);
      // Een latere keuze op de andere kopie. De klok van de test staat stil,
      // dus de gedeelde regel krijgt hier zelf een later tijdstip.
      await TrackPreferenceStore.saveAudio(
        _pleyaEpisode('e2'),
        language: 'en',
        serverAccountId: 'acct',
        seriesIds: _numbers,
      );
      final stored = settings.read(SettingsService.trackLanguagePreferences);
      final own = stored['|show:guid:plex://show/5d9c08254eefaa001f5daa1e']!;
      final shared = stored['|show:tmdb:95396']!;
      await settings.write(SettingsService.trackLanguagePreferences, {
        ...stored,
        '|show:tmdb:95396': TrackLanguageChoice(audioLanguage: shared.audioLanguage, updatedAt: own.updatedAt + 1),
      });
      expect((await TrackPreferenceStore.read(_plexEpisode('e3'), seriesIds: _numbers))?.audioLanguage, 'en');

      // Andersom: een oudere gedeelde regel verdringt de eigen keuze niet.
      await settings.write(SettingsService.trackLanguagePreferences, {
        ...stored,
        '|show:tmdb:95396': TrackLanguageChoice(audioLanguage: shared.audioLanguage, updatedAt: own.updatedAt - 1),
      });
      expect((await TrackPreferenceStore.read(_plexEpisode('e3'), seriesIds: _numbers))?.audioLanguage, 'dut');
    });
  });

  group('zonder bewezen identiteit deelt niets', () {
    test('gelijke titel zonder nummers: de andere server kiest zelf', () async {
      expect(
        await _nextEpisodeAudio(_plexEpisode('e1'), 'dut', _pleyaEpisode('e2'), 'nl', firstIds: null, secondIds: null),
        'eng',
      );
    });

    test('de schrijver kent het nummer, de lezer niet', () async {
      expect(await _nextEpisodeAudio(_plexEpisode('e1'), 'dut', _pleyaEpisode('e2'), 'nl', secondIds: null), 'eng');
    });

    test('een ander nummer is een andere serie, ook bij dezelfde titel', () async {
      expect(
        await _nextEpisodeAudio(
          _plexEpisode('e1'),
          'dut',
          _pleyaEpisode('e2'),
          'nl',
          secondIds: const ExternalIds(tmdb: 7, tvdb: 8),
        ),
        'eng',
      );
    });

    test('alleen een IMDb-nummer telt niet', () async {
      expect(
        await _nextEpisodeAudio(
          _plexEpisode('e1'),
          'dut',
          _pleyaEpisode('e2'),
          'nl',
          firstIds: const ExternalIds(imdb: 'tt1'),
          secondIds: const ExternalIds(imdb: 'tt1'),
        ),
        'eng',
      );
    });

    test('een film deelt niet op het nummer', () async {
      final film = MediaItem(id: 'f1', backend: MediaBackend.plex, kind: MediaKind.movie, serverId: 'plex');
      await TrackPreferenceStore.saveAudio(film, language: 'dut', seriesIds: _numbers);
      expect(
        await TrackPreferenceStore.read(_pleyaEpisode('e2'), serverAccountId: 'acct', seriesIds: _numbers),
        isNull,
      );
      expect(TrackPreferenceStore.sharedSeriesKeysFor(film, _numbers), isEmpty);
    });
  });

  group('wie de keuze ziet', () {
    test('een ander profiel ziet de gedeelde keuze niet', () async {
      final storage = await StorageService.getInstance();
      await storage.setActiveProfileId('een');
      await TrackPreferenceStore.saveAudio(_plexEpisode('e1'), language: 'dut', seriesIds: _numbers);
      await storage.setActiveProfileId('twee');
      expect(
        await TrackPreferenceStore.read(_pleyaEpisode('e2'), serverAccountId: 'acct', seriesIds: _numbers),
        isNull,
      );
      await storage.setActiveProfileId('een');
      expect(
        (await TrackPreferenceStore.read(
          _pleyaEpisode('e2'),
          serverAccountId: 'acct',
          seriesIds: _numbers,
        ))?.audioLanguage,
        'dut',
      );
    });

    test('een ander account op dezelfde Pleya Server ziet de keuze niet en raakt de eigen niet kwijt', () async {
      await TrackPreferenceStore.saveAudio(
        _pleyaEpisode('e1'),
        language: 'nl',
        serverAccountId: 'a',
        seriesIds: _numbers,
      );
      expect(await TrackPreferenceStore.read(_pleyaEpisode('e2'), serverAccountId: 'b', seriesIds: _numbers), isNull);
      await TrackPreferenceStore.saveAudio(
        _pleyaEpisode('e1'),
        language: 'fr',
        serverAccountId: 'b',
        seriesIds: _numbers,
      );
      expect(
        (await TrackPreferenceStore.read(
          _pleyaEpisode('e2'),
          serverAccountId: 'a',
          seriesIds: _numbers,
        ))?.audioLanguage,
        'nl',
      );
    });
  });

  group('beheer en bestaande keuzes', () {
    test('een serie staat een keer in de lijst, en wissen haalt beide regels weg', () async {
      await TrackPreferenceStore.saveAudio(_plexEpisode('e1'), language: 'dut', seriesIds: _numbers);
      final rows = await TrackPreferenceStore.readAllForActiveScope();
      expect(rows, hasLength(1));
      expect(rows.single.key, startsWith('show:guid:'));

      await TrackPreferenceStore.clearKey(rows.single.key);
      expect(await TrackPreferenceStore.readAllForActiveScope(), isEmpty);
      expect(
        await TrackPreferenceStore.read(_pleyaEpisode('e2'), serverAccountId: 'acct', seriesIds: _numbers),
        isNull,
      );
      expect(await TrackPreferenceStore.read(_plexEpisode('e2'), seriesIds: _numbers), isNull);
    });

    test('"Gebruik globale voorkeur" op de titel wist ook de gedeelde regel', () async {
      await TrackPreferenceStore.saveAudio(_plexEpisode('e1'), language: 'dut', seriesIds: _numbers);
      await TrackPreferenceStore.clear(_plexEpisode('e1'), seriesIds: _numbers);
      expect(
        await TrackPreferenceStore.read(_pleyaEpisode('e2'), serverAccountId: 'acct', seriesIds: _numbers),
        isNull,
      );
    });

    test('een keuze van voor deze wijziging blijft gelden op haar eigen server', () async {
      await TrackPreferenceStore.saveAudio(_plexEpisode('e1'), language: 'dut');
      expect((await TrackPreferenceStore.read(_plexEpisode('e2'), seriesIds: _numbers))?.audioLanguage, 'dut');
      expect(await TrackPreferenceStore.readAllForActiveScope(), hasLength(1));
    });
  });
}
