/// DEC-XXX: de seriekeuze voor audio en ondertitels geldt ook voor de kopie van
/// dezelfde serie op een andere server, alleen bij een gelijk TMDB- of
/// TVDB-nummer. Melding 27 december 2026: Nederlands gekozen, de volgende
/// aflevering speelde via de andere server en stond weer op Engels.
library;

import 'dart:async';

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

/// Houdt het zetten van het eerste audiospoor vast tot [gate] opent.
class _GatedPlayer extends _FakePlayer {
  _GatedPlayer(super.tracks);
  final gate = Completer<void>();
  @override
  Future<void> selectAudioTrack(AudioTrack t) async {
    selectedAudio.add(t);
    if (!gate.isCompleted) await gate.future;
  }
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

/// Een later tijdstip voor de volgende schrijf.
Future<void> _later() => Future<void>.delayed(const Duration(milliseconds: 3));

/// Wacht tot [done] waar is; de opzoeking loopt los van de aanroeper.
Future<void> _settle(FutureOr<bool> Function() done) async {
  for (var i = 0; i < 200 && !await done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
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
      await TrackPreferenceStore.saveAudio(_plexEpisode('e1'), language: 'dut');
      final stored = settings.read(SettingsService.trackLanguagePreferences);
      final own = stored['|show:guid:plex://show/5d9c08254eefaa001f5daa1e']!;
      await settings.write(SettingsService.trackLanguagePreferences, {
        ...stored,
        '|show:tmdb:95396': TrackLanguageChoice(audioLanguage: 'en', updatedAt: own.updatedAt + 1),
      });
      expect((await TrackPreferenceStore.read(_plexEpisode('e3'), seriesIds: _numbers))?.audioLanguage, 'en');

      // Andersom: een oudere gedeelde regel verdringt de eigen keuze niet.
      await settings.write(SettingsService.trackLanguagePreferences, {
        ...stored,
        '|show:tmdb:95396': TrackLanguageChoice(audioLanguage: 'en', updatedAt: own.updatedAt - 1),
      });
      expect((await TrackPreferenceStore.read(_plexEpisode('e3'), seriesIds: _numbers))?.audioLanguage, 'dut');
    });

    test('de schrijver kent beide nummers, de lezer alleen het TVDB-nummer', () async {
      await TrackPreferenceStore.saveAudio(_plexEpisode('e1'), language: 'dut', seriesIds: _numbers);
      final choice = await TrackPreferenceStore.read(
        _pleyaEpisode('e2'),
        serverAccountId: 'acct',
        seriesIds: const ExternalIds(tvdb: 371980),
      );
      expect(choice?.audioLanguage, 'dut');
    });

    test('een nieuwere keuze onder het andere nummer wordt gezien', () async {
      await TrackPreferenceStore.saveAudio(_plexEpisode('e1'), language: 'dut', seriesIds: _numbers);
      await _later();
      // Deze server kent alleen het TVDB-nummer.
      await TrackPreferenceStore.saveAudio(
        _pleyaEpisode('e2'),
        language: 'fr',
        serverAccountId: 'acct',
        seriesIds: const ExternalIds(tvdb: 371980),
      );
      expect((await TrackPreferenceStore.read(_plexEpisode('e3'), seriesIds: _numbers))?.audioLanguage, 'fr');
    });

    test('van twee gedeelde regels geldt de nieuwste, niet de eerste', () async {
      // Zo komt het binnen van een ander toestel: elk nummer zijn eigen regel.
      await (await SettingsService.getInstance()).write(SettingsService.trackLanguagePreferences, {
        '|show:tmdb:95396': const TrackLanguageChoice(audioLanguage: 'dut', updatedAt: 1000),
        '|show:tvdb:371980': const TrackLanguageChoice(audioLanguage: 'fr', updatedAt: 2000),
      });
      expect((await TrackPreferenceStore.read(_plexEpisode('e3'), seriesIds: _numbers))?.audioLanguage, 'fr');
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

  group('het account hoort bij zijn server', () {
    test('een keuze van de ene Pleya Server geldt op een tweede, met een ander account-id', () async {
      await TrackPreferenceStore.saveAudio(
        _pleyaEpisode('e1'),
        language: 'nl',
        serverAccountId: 'a',
        seriesIds: _numbers,
      );
      final second = _pleyaEpisode('e2').copyWith(serverId: 'pleya2', grandparentId: 'andere-uuid');
      expect((await TrackPreferenceStore.read(second, serverAccountId: 'z', seriesIds: _numbers))?.audioLanguage, 'nl');
    });

    test('een schrijf op Plex erft het account-id van Pleya Server niet', () async {
      final settings = await SettingsService.getInstance();
      await TrackPreferenceStore.saveAudio(
        _pleyaEpisode('e1'),
        language: 'nl',
        serverAccountId: 'a',
        seriesIds: _numbers,
      );
      await _later();
      await TrackPreferenceStore.saveSubtitle(_plexEpisode('e2'), language: 'dut', seriesIds: _numbers);
      final shared = settings.read(SettingsService.trackLanguagePreferences)['|show:tmdb:95396']!;
      expect(shared.provenance?.serverId, 'plex');
      expect(shared.provenance?.serverAccountId, isNull);
      // Onder een nummer staat alleen wat nodig is; de rij komt van de eigen regel.
      expect((shared.provenance?.title, shared.provenance?.deviceName), (null, null));
    });
  });

  group('de opzoeking houdt niets op', () {
    test('de selectie wacht niet op de nummers en past de gedeelde keuze toe zodra ze er zijn', () async {
      await TrackPreferenceStore.saveAudio(_plexEpisode('e1'), language: 'dut', seriesIds: _numbers);

      final answer = Completer<ExternalIds?>();
      var asked = 0;
      final player = _player('nl');
      final manager = TrackManager(
        player: player,
        isActive: () => true,
        metadata: _pleyaEpisode('e2'),
        serverAccountId: 'acct',
        getProfileSettings: () => null,
        waitForProfileSettings: () async {},
        readSeriesIds: (_) {
          asked++;
          return answer.future;
        },
      );
      addTearDown(manager.dispose);
      expect(asked, 1, reason: 'gevraagd bij het bouwen van de manager');

      await manager.applyTrackSelection().timeout(const Duration(seconds: 1));
      expect(player.selectedAudio.last.language, 'eng', reason: 'de nummers zijn er nog niet');

      answer.complete(_numbers);
      await _settle(() => player.selectedAudio.last.language == 'nl');
      expect(player.selectedAudio.last.language, 'nl');
      expect(asked, 1);

      // De keuze staat nu ook onder de eigen sleutel: de volgende start heeft
      // de nummers niet nodig.
      expect((await TrackPreferenceStore.read(_pleyaEpisode('e3'), serverAccountId: 'acct'))?.audioLanguage, 'dut');
    });

    test('een keuze tijdens de opzoeking staat direct onder de eigen sleutel en wordt daarna gedeeld', () async {
      final answer = Completer<ExternalIds?>();
      final manager = TrackManager(
        player: _player('dut'),
        isActive: () => true,
        metadata: _plexEpisode('e1'),
        getProfileSettings: () => null,
        waitForProfileSettings: () async {},
        readSeriesIds: (_) => answer.future,
      );
      addTearDown(manager.dispose);
      await manager.onAudioTrackChanged(const AudioTrack(id: '2', language: 'dut')).timeout(const Duration(seconds: 1));
      expect((await TrackPreferenceStore.read(_plexEpisode('e2')))?.audioLanguage, 'dut');
      Future<TrackLanguageChoice?> onPleya() =>
          TrackPreferenceStore.read(_pleyaEpisode('e2'), serverAccountId: 'acct', seriesIds: _numbers);
      expect(await onPleya(), isNull);

      answer.complete(_numbers);
      TrackLanguageChoice? found;
      await _settle(() async => (found = await onPleya()) != null);
      expect(found?.audioLanguage, 'dut');
    });

    test('een mislukte opzoeking wordt een keer gevraagd en kost de keuze niet', () async {
      var asked = 0;
      final manager = TrackManager(
        player: _player('dut'),
        isActive: () => true,
        metadata: _plexEpisode('e1'),
        getProfileSettings: () => null,
        waitForProfileSettings: () async {},
        readSeriesIds: (_) async {
          asked++;
          throw StateError('geen antwoord');
        },
      );
      addTearDown(manager.dispose);
      await manager.onAudioTrackChanged(const AudioTrack(id: '2', language: 'dut'));
      await manager.onSubtitleTrackChanged(const SubtitleTrack(id: 's2', language: 'dut'));
      expect(asked, 1);
      final choice = await TrackPreferenceStore.read(_plexEpisode('e2'));
      expect((choice?.audioLanguage, choice?.subtitleLanguage), ('dut', 'dut'));
    });

    test('een nieuwere keuze van de andere kopie gaat naar de Plex-serie', () async {
      await TrackPreferenceStore.saveAudio(
        _pleyaEpisode('e1'),
        language: 'nl',
        serverAccountId: 'acct',
        seriesIds: _numbers,
      );
      final sent = <(String, String?)>[];
      final player = _player('dut');
      final manager = TrackManager(
        player: player,
        isActive: () => true,
        metadata: _plexEpisode('e2'),
        getProfileSettings: () => null,
        waitForProfileSettings: () async {},
        readSeriesIds: (_) async => _numbers,
        persistSeriesLanguage: ({required seriesRatingKey, audioLanguage, subtitleLanguage, subtitleMode}) async {
          sent.add((seriesRatingKey, audioLanguage));
        },
      );
      addTearDown(manager.dispose);
      await _settle(() => sent.isNotEmpty);
      expect(sent, [('4021', 'nl')]);

      // Geen nieuwere keuze: er gaat niets naar de server.
      sent.clear();
      final again = TrackManager(
        player: player,
        isActive: () => true,
        metadata: _plexEpisode('e3'),
        getProfileSettings: () => null,
        waitForProfileSettings: () async {},
        readSeriesIds: (_) async => _numbers,
        persistSeriesLanguage: ({required seriesRatingKey, audioLanguage, subtitleLanguage, subtitleMode}) async {
          sent.add((seriesRatingKey, audioLanguage));
        },
      );
      addTearDown(again.dispose);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(sent, isEmpty);
    });
  });

  group('het antwoord komt tijdens de selectie', () {
    // De speler houdt het zetten van het eerste spoor vast, zodat het antwoord
    // midden in de lopende selectie binnenkomt.
    Future<({_GatedPlayer player, TrackManager manager, Completer<ExternalIds?> answer})> midSelection() async {
      await TrackPreferenceStore.saveAudio(_plexEpisode('e1'), language: 'dut', seriesIds: _numbers);
      final answer = Completer<ExternalIds?>();
      final player = _GatedPlayer(_player('nl').state.tracks);
      final manager = TrackManager(
        player: player,
        isActive: () => true,
        metadata: _pleyaEpisode('e2'),
        serverAccountId: 'acct',
        getProfileSettings: () => null,
        waitForProfileSettings: () async {},
        readSeriesIds: (_) => answer.future,
      );
      addTearDown(manager.dispose);
      unawaited(manager.applyTrackSelection());
      await _settle(() => player.selectedAudio.isNotEmpty);
      expect(player.selectedAudio.single.language, 'eng', reason: 'gelezen zonder nummers');
      answer.complete(_numbers);
      await _settle(() async => await TrackPreferenceStore.read(_pleyaEpisode('e3'), serverAccountId: 'acct') != null);
      return (player: player, manager: manager, answer: answer);
    }

    test('de overgenomen keuze wordt daarna alsnog toegepast, een keer', () async {
      final run = await midSelection();
      run.player.gate.complete();
      await _settle(() => run.player.selectedAudio.last.language == 'nl');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect([for (final t in run.player.selectedAudio) t.language], ['eng', 'nl']);
    });

    test('nooit over een keuze heen die de kijker intussen zelf maakte, ook zonder taalcode', () async {
      final run = await midSelection();
      await run.manager.onAudioTrackChanged(const AudioTrack(id: '9', title: 'Commentaar'));
      run.player.gate.complete();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect([for (final t in run.player.selectedAudio) t.language], ['eng']);
    });

    test('na dispose zet een laat antwoord geen spoor meer', () async {
      await TrackPreferenceStore.saveAudio(_plexEpisode('e1'), language: 'dut', seriesIds: _numbers);
      final answer = Completer<ExternalIds?>();
      final player = _player('nl');
      final manager = TrackManager(
        player: player,
        isActive: () => true,
        metadata: _pleyaEpisode('e2'),
        serverAccountId: 'acct',
        getProfileSettings: () => null,
        waitForProfileSettings: () async {},
        readSeriesIds: (_) => answer.future,
      );
      await manager.applyTrackSelection();
      manager.dispose();
      answer.complete(_numbers);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect([for (final t in player.selectedAudio) t.language], ['eng']);
      expect(await TrackPreferenceStore.read(_pleyaEpisode('e3'), serverAccountId: 'acct'), isNull);
    });
  });

  group('audio en ondertitels worden per veld samengevoegd', () {
    test('audio op Plex, later alleen ondertitels uit op Pleya Server: beide blijven, op beide servers', () async {
      await TrackPreferenceStore.saveAudio(_plexEpisode('e1'), language: 'dut');
      await _later();
      await TrackPreferenceStore.saveSubtitle(_pleyaEpisode('e1'), off: true, serverAccountId: 'acct');
      await TrackPreferenceStore.alignShared(_pleyaEpisode('e2'), _numbers, serverAccountId: 'acct');
      await TrackPreferenceStore.alignShared(_plexEpisode('e2'), _numbers);
      await TrackPreferenceStore.alignShared(_pleyaEpisode('e3'), _numbers, serverAccountId: 'acct');

      final onPlex = await TrackPreferenceStore.read(_plexEpisode('e3'));
      final onPleya = await TrackPreferenceStore.read(_pleyaEpisode('e4'), serverAccountId: 'acct');
      expect((onPlex?.audioLanguage, onPlex?.subtitlesOff), ('dut', true));
      expect((onPleya?.audioLanguage, onPleya?.subtitlesOff), ('dut', true));
      expect(await TrackPreferenceStore.readAllForActiveScope(), hasLength(1));
    });

    test('een ondertitel gekozen voordat het nummer er is wist de gedeelde audiotaal niet', () async {
      await TrackPreferenceStore.saveAudio(_plexEpisode('e1'), language: 'dut', seriesIds: _numbers);
      await TrackPreferenceStore.saveSubtitle(_plexEpisode('e1'), language: 'dut', seriesIds: _numbers);
      await _later();
      // De andere server, het nummer nog onbekend.
      await TrackPreferenceStore.saveSubtitle(_pleyaEpisode('e2'), language: 'en', serverAccountId: 'acct');
      await TrackPreferenceStore.alignShared(_pleyaEpisode('e2'), _numbers, serverAccountId: 'acct');

      final onPleya = await TrackPreferenceStore.read(_pleyaEpisode('e3'), serverAccountId: 'acct');
      final onPlex = await TrackPreferenceStore.read(_plexEpisode('e3'), seriesIds: _numbers);
      expect((onPleya?.audioLanguage, onPleya?.subtitleLanguage), ('dut', 'en'));
      expect((onPlex?.audioLanguage, onPlex?.subtitleLanguage), ('dut', 'en'));
    });
  });

  group('een server die de keuze zelf bewaart', () {
    TrackManager personal(
      _FakePlayer player, {
      required Future<TrackLanguageChoice?> Function(String) server,
      required List<TrackLanguageChoice> sent,
    }) {
      final manager = TrackManager(
        player: player,
        isActive: () => true,
        metadata: _pleyaEpisode('e2'),
        serverAccountId: 'acct',
        readServerLanguage: server,
        persistServerLanguage: (_, choice) async => sent.add(choice),
        getProfileSettings: () => null,
        waitForProfileSettings: () async {},
        readSeriesIds: (_) async => _numbers,
      );
      addTearDown(manager.dispose);
      return manager;
    }

    test('een oudere keuze van Plex overschrijft de keuze op de server niet', () async {
      await TrackPreferenceStore.saveAudio(_plexEpisode('e1'), language: 'dut', seriesIds: _numbers);
      final sent = <TrackLanguageChoice>[];
      final player = _player('nl');
      final manager = personal(
        player,
        // Gisteren elders op dezelfde server gekozen.
        server: (_) async => const TrackLanguageChoice(audioLanguage: 'en', updatedAt: 0),
        sent: sent,
      );
      await manager.applyTrackSelection();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect({for (final t in player.selectedAudio) t.language}, {'eng'});
      expect(sent, isEmpty, reason: 'niets teruggeschreven zonder handeling');
      // De keuze van Plex blijft voor Plex staan.
      expect((await TrackPreferenceStore.read(_plexEpisode('e3'), seriesIds: _numbers))?.audioLanguage, 'dut');
    });

    test('wat de server niet heeft wordt wel aangevuld, zonder terugschrijven', () async {
      await TrackPreferenceStore.saveAudio(_plexEpisode('e1'), language: 'dut', seriesIds: _numbers);
      await TrackPreferenceStore.saveSubtitle(_plexEpisode('e1'), language: 'dut', seriesIds: _numbers);
      final sent = <TrackLanguageChoice>[];
      final player = _player('nl');
      final manager = personal(
        player,
        server: (_) async => const TrackLanguageChoice(audioLanguage: 'en', updatedAt: 0),
        sent: sent,
      );
      await manager.applyTrackSelection();
      await _settle(() => player.selectedSubtitle.isNotEmpty && player.selectedSubtitle.last.language == 'nl');
      expect(player.selectedSubtitle.last.language, 'nl');
      expect(player.selectedAudio.last.language, 'eng');
      expect(sent, isEmpty);
    });

    test('wie alleen een ondertitel kiest, stuurt alleen de ondertitel naar de server', () async {
      await TrackPreferenceStore.saveAudio(_plexEpisode('e1'), language: 'dut', seriesIds: _numbers);
      final sent = <TrackLanguageChoice>[];
      final player = _player('nl');
      final manager = personal(
        player,
        server: (_) async => const TrackLanguageChoice(audioLanguage: 'en', updatedAt: 0),
        sent: sent,
      );
      await manager.applyTrackSelection();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(manager.knownSeriesIds(), isNotNull, reason: 'de nummers zijn bekend als de kijker kiest');

      await manager.onSubtitleTrackChanged(SubtitleTrack.off);
      expect(sent, hasLength(1));
      expect((sent.single.hasAudio, sent.single.subtitlesOff), (false, true));
      // Ook op het toestel blijft de audiotaal die van de server.
      final own = await TrackPreferenceStore.read(_pleyaEpisode('e3'), serverAccountId: 'acct');
      expect((own?.hasAudio, own?.subtitlesOff), (false, true));
      // De andere kopie houdt haar audiotaal en krijgt de ondertitelkeuze erbij.
      await TrackPreferenceStore.alignShared(_plexEpisode('e2'), _numbers);
      final onPlex = await TrackPreferenceStore.read(_plexEpisode('e3'));
      expect((onPlex?.audioLanguage, onPlex?.subtitlesOff), ('dut', true));
    });

    test('een keuze die niet verstuurd kon worden gaat met de volgende mee, de rest niet', () async {
      var online = false;
      final sent = <TrackLanguageChoice>[];
      final manager = TrackManager(
        player: _player('nl'),
        isActive: () => true,
        metadata: _pleyaEpisode('e1'),
        serverAccountId: 'acct',
        isServerLanguageCurrent: () => online,
        readServerLanguage: (_) async => null,
        persistServerLanguage: (_, choice) async => sent.add(choice),
        getProfileSettings: () => null,
        waitForProfileSettings: () async {},
      );
      addTearDown(manager.dispose);
      await manager.onAudioTrackChanged(const AudioTrack(id: '2', language: 'nl'));
      online = true;
      await manager.onSubtitleTrackChanged(SubtitleTrack.off);
      expect(sent, hasLength(1));
      expect((sent.single.audioLanguage, sent.single.subtitlesOff), ('nl', true));

      await manager.onSubtitleTrackChanged(const SubtitleTrack(id: 's2', language: 'nl'));
      expect((sent.last.hasAudio, sent.last.subtitleLanguage), (false, 'nl'));
    });

    test('een ondertitel kiezen op Pleya Server en daarna op Plex laat de audiotaal van Plex staan', () async {
      await TrackPreferenceStore.saveAudio(_plexEpisode('e1'), language: 'dut', seriesIds: _numbers);
      await _later();
      await TrackPreferenceStore.saveSubtitle(
        _pleyaEpisode('e2'),
        language: 'en',
        serverAccountId: 'acct',
        seriesIds: _numbers,
        ownOnly: true,
      );
      // Een derde server leest intussen nog steeds Nederlands.
      final third = MediaItem(
        id: 'j1',
        backend: MediaBackend.jellyfin,
        kind: MediaKind.episode,
        serverId: 'jf',
        grandparentId: 'serie-jf',
      );
      final onThird = await TrackPreferenceStore.read(third, seriesIds: _numbers);
      expect((onThird?.audioLanguage, onThird?.subtitleLanguage), ('dut', 'en'));

      await _later();
      // De detailpagina van de Plex-kopie.
      await TrackPreferenceStore.saveSubtitle(_plexEpisode('e3'), language: 'fr', seriesIds: _numbers);
      final onPlex = await TrackPreferenceStore.read(_plexEpisode('e4'), seriesIds: _numbers);
      expect((onPlex?.audioLanguage, onPlex?.subtitleLanguage), ('dut', 'fr'));
      // Op Pleya Server blijft de eigen regel bij wat daar gekozen is.
      final own = await TrackPreferenceStore.read(_pleyaEpisode('e3'), serverAccountId: 'acct');
      expect((own?.hasAudio, own?.subtitleLanguage), (false, 'en'));
    });

    test(
      'antwoordt de server even niet en kiest de kijker een ondertitel, dan is de volgende aflevering Nederlands',
      () async {
        await TrackPreferenceStore.saveAudio(_plexEpisode('e1'), language: 'dut', seriesIds: _numbers);
        await _later();
        final sent = <TrackLanguageChoice>[];
        final one = personal(_player('nl'), server: (_) async => throw StateError('geen antwoord'), sent: sent);
        await one.applyTrackSelection();
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(one.knownSeriesIds(), isNotNull);
        await one.onSubtitleTrackChanged(SubtitleTrack.off);
        expect((sent.single.hasAudio, sent.single.subtitlesOff), (false, true));

        // De volgende aflevering in een nieuwe speler; de server antwoordt weer en heeft geen audiotaal.
        final player = _player('nl');
        final two = TrackManager(
          player: player,
          isActive: () => true,
          metadata: _pleyaEpisode('e3'),
          serverAccountId: 'acct',
          readServerLanguage: (_) async => const TrackLanguageChoice(subtitlesOff: true, updatedAt: 0),
          persistServerLanguage: (_, choice) async => sent.add(choice),
          getProfileSettings: () => null,
          waitForProfileSettings: () async {},
          readSeriesIds: (_) async => _numbers,
        );
        addTearDown(two.dispose);
        await two.applyTrackSelection();
        await _settle(() => player.selectedAudio.isNotEmpty && player.selectedAudio.last.language == 'nl');
        expect(player.selectedAudio.last.language, 'nl');
      },
    );

    test('een tweede keuze tijdens het versturen wordt niet vergeten', () async {
      var online = true;
      final gate = Completer<void>();
      final sent = <TrackLanguageChoice>[];
      final manager = TrackManager(
        player: _player('nl'),
        isActive: () => true,
        metadata: _pleyaEpisode('e1'),
        serverAccountId: 'acct',
        isServerLanguageCurrent: () => online,
        readServerLanguage: (_) async => null,
        persistServerLanguage: (_, choice) async {
          sent.add(choice);
          if (!gate.isCompleted) await gate.future;
        },
        getProfileSettings: () => null,
        waitForProfileSettings: () async {},
      );
      addTearDown(manager.dispose);
      final first = manager.onAudioTrackChanged(const AudioTrack(id: '2', language: 'nl'));
      await _settle(() => sent.isNotEmpty);
      online = false;
      await manager.onSubtitleTrackChanged(SubtitleTrack.off);
      online = true;
      gate.complete();
      await first;
      await manager.onAudioTrackChanged(const AudioTrack(id: '1', language: 'eng'));
      expect((sent.last.audioLanguage, sent.last.subtitlesOff), ('eng', true));
    });

    test('heeft de server niets, dan geldt de keuze van de andere kopie', () async {
      await TrackPreferenceStore.saveAudio(_plexEpisode('e1'), language: 'dut', seriesIds: _numbers);
      final sent = <TrackLanguageChoice>[];
      final player = _player('nl');
      final manager = personal(player, server: (_) async => null, sent: sent);
      await manager.applyTrackSelection();
      await _settle(() => player.selectedAudio.isNotEmpty && player.selectedAudio.last.language == 'nl');
      expect(player.selectedAudio.last.language, 'nl');
      expect(sent, isEmpty);
    });

    test('antwoordt de server niet, dan wordt er niets overgenomen', () async {
      await TrackPreferenceStore.saveAudio(_plexEpisode('e1'), language: 'dut', seriesIds: _numbers);
      final sent = <TrackLanguageChoice>[];
      final player = _player('nl');
      final manager = personal(player, server: (_) async => throw StateError('geen antwoord'), sent: sent);
      await manager.applyTrackSelection();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect({for (final t in player.selectedAudio) t.language}, {'eng'});
      expect(await TrackPreferenceStore.read(_pleyaEpisode('e3'), serverAccountId: 'acct'), isNull);
    });
  });

  group('tegenstrijdige nummers', () {
    const other = ExternalIds(tmdb: 777, tvdb: 371980);

    test('hetzelfde TVDB-nummer met een ander TMDB-nummer deelt niet', () async {
      await TrackPreferenceStore.saveAudio(_plexEpisode('e1'), language: 'dut', seriesIds: _numbers);
      expect(await TrackPreferenceStore.read(_pleyaEpisode('e2'), serverAccountId: 'acct', seriesIds: other), isNull);
      expect(await TrackPreferenceStore.alignShared(_pleyaEpisode('e2'), other, serverAccountId: 'acct'), isFalse);
      expect(await TrackPreferenceStore.read(_pleyaEpisode('e3'), serverAccountId: 'acct'), isNull);
      // Een derde serie met alleen dat andere TMDB-nummer krijgt de keuze ook niet.
      expect(
        await TrackPreferenceStore.read(
          _pleyaEpisode('e9').copyWith(grandparentId: 'derde'),
          serverAccountId: 'acct',
          seriesIds: const ExternalIds(tmdb: 777),
        ),
        isNull,
      );
    });

    test('een keuze voor de ene serie laat die van de andere staan', () async {
      await TrackPreferenceStore.saveAudio(_plexEpisode('e1'), language: 'dut', seriesIds: _numbers);
      await _later();
      await TrackPreferenceStore.saveAudio(
        _pleyaEpisode('e2'),
        language: 'fr',
        serverAccountId: 'acct',
        seriesIds: other,
      );
      expect((await TrackPreferenceStore.read(_plexEpisode('e3'), seriesIds: _numbers))?.audioLanguage, 'dut');
      expect(
        (await TrackPreferenceStore.read(
          _pleyaEpisode('e3'),
          serverAccountId: 'acct',
          seriesIds: other,
        ))?.audioLanguage,
        'fr',
      );
    });

    test('delen na het antwoord laat de keuze van de andere serie staan', () async {
      await TrackPreferenceStore.saveAudio(_plexEpisode('e1'), language: 'dut', seriesIds: _numbers);
      await _later();
      await TrackPreferenceStore.saveAudio(_pleyaEpisode('e2'), language: 'fr', serverAccountId: 'acct');
      await TrackPreferenceStore.alignShared(_pleyaEpisode('e2'), other, serverAccountId: 'acct');
      expect((await TrackPreferenceStore.read(_plexEpisode('e3')))?.audioLanguage, 'dut');
      expect((await TrackPreferenceStore.read(_plexEpisode('e3'), seriesIds: _numbers))?.audioLanguage, 'dut');
    });

    test('kent de lezer alleen het gedeelde nummer, dan is er geen tegenspraak', () async {
      await TrackPreferenceStore.saveAudio(_plexEpisode('e1'), language: 'dut', seriesIds: _numbers);
      final choice = await TrackPreferenceStore.read(
        _pleyaEpisode('e2'),
        serverAccountId: 'acct',
        seriesIds: const ExternalIds(tvdb: 371980),
      );
      expect(choice?.audioLanguage, 'dut');
    });
  });

  group('regels zonder tijdstip', () {
    test('wissen van de ene serie laat een andere met dezelfde taal staan', () async {
      await (await SettingsService.getInstance()).write(SettingsService.trackLanguagePreferences, {
        '|serie-a': const TrackLanguageChoice(audioLanguage: 'dut', updatedAt: 0),
        '|serie-b': const TrackLanguageChoice(audioLanguage: 'dut', updatedAt: 0),
      });
      expect(await TrackPreferenceStore.readAllForActiveScope(), hasLength(2));
      await TrackPreferenceStore.clearKey('serie-a');
      final rows = await TrackPreferenceStore.readAllForActiveScope();
      expect([for (final row in rows) row.key], ['serie-b']);
    });
  });

  group('de grens telt keuzes', () {
    test('zestig series op twee servers blijven er zestig, ook na alleen afspelen', () async {
      for (var i = 0; i < 60; i++) {
        final numbers = ExternalIds(tmdb: 1000 + i, tvdb: 5000 + i);
        final onPlex = MediaItem(
          id: 'p$i',
          backend: MediaBackend.plex,
          kind: MediaKind.episode,
          serverId: 'plex',
          grandparentId: 'plex-serie-$i',
          grandparentTitle: 'Serie $i',
        );
        final onPleya = _pleyaEpisode('q$i').copyWith(grandparentId: 'pleya-serie-$i');
        await TrackPreferenceStore.saveAudio(onPlex, language: 'dut', seriesIds: numbers);
        await _later();
        await TrackPreferenceStore.alignShared(onPleya, numbers, serverAccountId: 'acct');
      }
      expect(await TrackPreferenceStore.readAllForActiveScope(), hasLength(60));
      for (final i in [0, 30, 59]) {
        final onPlex = MediaItem(
          id: 'x$i',
          backend: MediaBackend.plex,
          kind: MediaKind.episode,
          serverId: 'plex',
          grandparentId: 'plex-serie-$i',
        );
        expect((await TrackPreferenceStore.read(onPlex))?.audioLanguage, 'dut', reason: 'serie $i');
      }
    });
  });

  group('de server is even niet bereikbaar', () {
    test('een keuze op Pleya Server blijft bewaard en geldt voor de sessie; alleen het sturen wacht', () async {
      var online = false;
      final sent = <TrackLanguageChoice>[];
      final manager = TrackManager(
        player: _player('nl'),
        isActive: () => true,
        metadata: _pleyaEpisode('e1'),
        serverAccountId: 'acct',
        isServerLanguageCurrent: () => online,
        persistServerLanguage: (_, choice) async => sent.add(choice),
        getProfileSettings: () => null,
        waitForProfileSettings: () async {},
      );
      addTearDown(manager.dispose);

      await manager.onAudioTrackChanged(const AudioTrack(id: '2', language: 'nl'));
      expect(manager.sessionIntent?.audioLanguage, 'nl', reason: 'de volgende aflevering in deze speler');
      expect((await TrackPreferenceStore.read(_pleyaEpisode('e2'), serverAccountId: 'acct'))?.audioLanguage, 'nl');
      expect(sent, isEmpty, reason: 'niets naar een server die niet de huidige is');

      // Bij de volgende keuze, met de server terug, gaat de hele keuze mee.
      online = true;
      await manager.onSubtitleTrackChanged(SubtitleTrack.off);
      expect(sent, hasLength(1));
      expect((sent.single.audioLanguage, sent.single.subtitlesOff), ('nl', true));
    });
  });

  group('beheer en bestaande keuzes', () {
    test('opnieuw kiezen op de andere server laat een rij over, en wissen haalt alles weg', () async {
      await TrackPreferenceStore.saveAudio(_plexEpisode('e1'), language: 'dut', seriesIds: _numbers);
      await _later();
      await TrackPreferenceStore.alignShared(_pleyaEpisode('e2'), _numbers, serverAccountId: 'acct');
      expect(await TrackPreferenceStore.readAllForActiveScope(), hasLength(1), reason: 'overgenomen is dezelfde keuze');
      await _later();
      await TrackPreferenceStore.saveAudio(
        _pleyaEpisode('e2'),
        language: 'fr',
        serverAccountId: 'acct',
        seriesIds: _numbers,
      );
      final rows = await TrackPreferenceStore.readAllForActiveScope();
      expect(rows, hasLength(1));
      expect(rows.single.choice.audioLanguage, 'fr');

      await TrackPreferenceStore.clearKey(rows.single.key);
      expect(await TrackPreferenceStore.readAllForActiveScope(), isEmpty);
      expect(await TrackPreferenceStore.read(_plexEpisode('e3'), seriesIds: _numbers), isNull);
      expect(
        await TrackPreferenceStore.read(_pleyaEpisode('e3'), serverAccountId: 'acct', seriesIds: _numbers),
        isNull,
      );
    });

    test('een oudere eigen keuze maakt plaats zodra die server de nieuwere overneemt', () async {
      await TrackPreferenceStore.saveAudio(_plexEpisode('e1'), language: 'dut');
      await _later();
      await TrackPreferenceStore.saveAudio(
        _pleyaEpisode('e2'),
        language: 'fr',
        serverAccountId: 'acct',
        seriesIds: _numbers,
      );
      expect(await TrackPreferenceStore.readAllForActiveScope(), hasLength(2), reason: 'Plex kent de nummers nog niet');

      expect(await TrackPreferenceStore.alignShared(_plexEpisode('e2'), _numbers), isTrue);
      final rows = await TrackPreferenceStore.readAllForActiveScope();
      expect(rows, hasLength(1));
      expect((await TrackPreferenceStore.read(_plexEpisode('e3')))?.audioLanguage, 'fr');

      await TrackPreferenceStore.clearKey(rows.single.key);
      expect(await TrackPreferenceStore.read(_plexEpisode('e3'), seriesIds: _numbers), isNull);
    });

    test('een keuze van voor het antwoord vervangt bij het delen ook de oude kopie op de andere server', () async {
      await TrackPreferenceStore.saveAudio(_plexEpisode('e1'), language: 'dut', seriesIds: _numbers);
      await _later();
      await TrackPreferenceStore.saveAudio(_pleyaEpisode('e2'), language: 'fr', serverAccountId: 'acct');
      expect(await TrackPreferenceStore.readAllForActiveScope(), hasLength(2));

      await TrackPreferenceStore.alignShared(_pleyaEpisode('e2'), _numbers, serverAccountId: 'acct');
      final rows = await TrackPreferenceStore.readAllForActiveScope();
      expect(rows, hasLength(1));
      expect(rows.single.choice.audioLanguage, 'fr');
      expect((await TrackPreferenceStore.read(_plexEpisode('e3'), seriesIds: _numbers))?.audioLanguage, 'fr');
    });

    test('wissen op de titel werkt ook op de server die de keuze nog niet overnam', () async {
      await TrackPreferenceStore.saveAudio(_plexEpisode('e1'), language: 'dut', seriesIds: _numbers);
      await TrackPreferenceStore.clear(_pleyaEpisode('e2'), seriesIds: _numbers);
      expect(await TrackPreferenceStore.read(_plexEpisode('e3'), seriesIds: _numbers), isNull);
      expect(await TrackPreferenceStore.readAllForActiveScope(), isEmpty);
    });

    test('wissen op de titel haalt ook de overgenomen keuze op de andere server weg', () async {
      await TrackPreferenceStore.saveAudio(_plexEpisode('e1'), language: 'dut', seriesIds: _numbers);
      await TrackPreferenceStore.alignShared(_pleyaEpisode('e2'), _numbers, serverAccountId: 'acct');
      await TrackPreferenceStore.clear(_plexEpisode('e1'), seriesIds: _numbers);
      expect(await TrackPreferenceStore.read(_pleyaEpisode('e3'), serverAccountId: 'acct'), isNull);
      expect(await TrackPreferenceStore.alignShared(_pleyaEpisode('e3'), _numbers, serverAccountId: 'acct'), isFalse);
      expect(await TrackPreferenceStore.read(_plexEpisode('e3'), seriesIds: _numbers), isNull);
    });

    test('overnemen maakt geen keuze: zonder opgeslagen keuze of met de schakelaar uit gebeurt er niets', () async {
      expect(await TrackPreferenceStore.alignShared(_plexEpisode('e1'), _numbers), isFalse);
      expect(await TrackPreferenceStore.readAllForActiveScope(), isEmpty);

      await TrackPreferenceStore.saveAudio(_plexEpisode('e1'), language: 'dut', seriesIds: _numbers);
      await PleyaProfileLanguagePreferenceStore.write(
        const PleyaProfileLanguagePreferences(audioLanguage: 'en', seeded: true, rememberPerSeries: false),
      );
      expect(await TrackPreferenceStore.alignShared(_pleyaEpisode('e2'), _numbers, serverAccountId: 'acct'), isFalse);
      expect(await TrackPreferenceStore.read(_pleyaEpisode('e3'), serverAccountId: 'acct'), isNull);
    });

    test('een ander account op dezelfde Pleya Server neemt de keuze niet over', () async {
      await TrackPreferenceStore.saveAudio(
        _pleyaEpisode('e1'),
        language: 'nl',
        serverAccountId: 'a',
        seriesIds: _numbers,
      );
      expect(await TrackPreferenceStore.alignShared(_pleyaEpisode('e2'), _numbers, serverAccountId: 'b'), isFalse);
      expect(await TrackPreferenceStore.read(_pleyaEpisode('e2'), serverAccountId: 'b', seriesIds: _numbers), isNull);
      expect(
        (await TrackPreferenceStore.read(
          _pleyaEpisode('e2'),
          serverAccountId: 'a',
          seriesIds: _numbers,
        ))?.audioLanguage,
        'nl',
      );
    });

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

  // Bevinding 28 december 2026: bij tegenspraak tussen servers stond een serie
  // meer dan een keer in Taal en ondertitels en liet wissen een regel staan.
  group('een rij per serie, ook als de servers iets anders hebben', () {
    Future<void> subtitleOnPleyaAfterAudioOnPlex() async {
      await TrackPreferenceStore.saveAudio(_plexEpisode('e1'), language: 'dut', seriesIds: _numbers);
      await _later();
      await TrackPreferenceStore.saveSubtitle(
        _pleyaEpisode('e2'),
        language: 'en',
        serverAccountId: 'acct',
        seriesIds: _numbers,
        ownOnly: true,
      );
    }

    Future<void> nothingLeft() async {
      expect(await TrackPreferenceStore.readAllForActiveScope(), isEmpty);
      final stored = (await SettingsService.getInstance()).read(SettingsService.trackLanguagePreferences);
      expect([
        for (final e in stored.entries)
          if (!e.value.isEmpty) e.key,
      ], isEmpty);
      // Afspelen op beide servers brengt niets terug.
      expect(
        await TrackPreferenceStore.alignShared(
          _pleyaEpisode('e5'),
          _numbers,
          serverAccountId: 'acct',
          serverChoice: const TrackLanguageChoice(audioLanguage: 'en', updatedAt: 0),
        ),
        isFalse,
      );
      expect(await TrackPreferenceStore.alignShared(_plexEpisode('e5'), _numbers), isFalse);
      expect(await TrackPreferenceStore.readAllForActiveScope(), isEmpty);
    }

    test('alleen een ondertitel kiezen op Pleya Server geeft een rij, met titel en de hele keuze', () async {
      await subtitleOnPleyaAfterAudioOnPlex();
      final rows = await TrackPreferenceStore.readAllForActiveScope();
      expect(rows, hasLength(1));
      expect(rows.single.choice.provenance?.title, 'Een serie');
      expect((rows.single.choice.audioLanguage, rows.single.choice.subtitleLanguage), ('dut', 'en'));
      expect((await TrackPreferenceStore.readGroup(rows.single.key)).map((m) => m.key), contains(rows.single.key));
      // Aan wat er speelt verandert niets.
      final own = await TrackPreferenceStore.read(_pleyaEpisode('e3'), serverAccountId: 'acct');
      expect((own?.hasAudio, own?.subtitleLanguage), (false, 'en'));
      final onPlex = await TrackPreferenceStore.read(_plexEpisode('e3'), seriesIds: _numbers);
      expect((onPlex?.audioLanguage, onPlex?.subtitleLanguage), ('dut', 'en'));
    });

    test('na afspelen op beide servers is het nog steeds een rij', () async {
      await subtitleOnPleyaAfterAudioOnPlex();
      const server = TrackLanguageChoice(audioLanguage: 'en', subtitleLanguage: 'en', updatedAt: 0);
      await TrackPreferenceStore.alignShared(
        _pleyaEpisode('e3'),
        _numbers,
        serverAccountId: 'acct',
        serverChoice: server,
      );
      expect(await TrackPreferenceStore.readAllForActiveScope(), hasLength(1));
      await TrackPreferenceStore.alignShared(_plexEpisode('e3'), _numbers);
      final rows = await TrackPreferenceStore.readAllForActiveScope();
      expect(rows, hasLength(1));
      expect((rows.single.choice.audioLanguage, rows.single.choice.subtitleLanguage), ('dut', 'en'));
      // De rij noemt ook de Pleya Server, zodat wissen het daar kan melden.
      expect(
        (await TrackPreferenceStore.readGroup(rows.single.key)).map((m) => m.choice.provenance?.serverId),
        containsAll(['plex', 'pleya']),
      );
    });

    test('wissen van die rij haalt alle regels weg en afspelen brengt niets terug', () async {
      await subtitleOnPleyaAfterAudioOnPlex();
      final rows = await TrackPreferenceStore.readAllForActiveScope();
      await TrackPreferenceStore.clearKey(rows.first.key);
      await nothingLeft();
    });

    test('wissen op de titel haalt bij de Pleya Server ook de keuze van de andere kopie weg', () async {
      await subtitleOnPleyaAfterAudioOnPlex();
      await TrackPreferenceStore.clear(_pleyaEpisode('e3'), seriesIds: _numbers);
      await nothingLeft();
    });

    test('gedeeltelijk overnemen bij alleen afspelen geeft een rij, en wissen haalt alles weg', () async {
      await TrackPreferenceStore.saveAudio(_plexEpisode('e1'), language: 'dut', seriesIds: _numbers);
      await TrackPreferenceStore.saveSubtitle(_plexEpisode('e1'), language: 'dut', seriesIds: _numbers);
      await _later();
      // De server heeft zelf een audiotaal, dus alleen de ondertitel wordt overgenomen.
      expect(
        await TrackPreferenceStore.alignShared(
          _pleyaEpisode('e2'),
          _numbers,
          serverAccountId: 'acct',
          serverChoice: const TrackLanguageChoice(audioLanguage: 'en', updatedAt: 0),
        ),
        isTrue,
      );
      final rows = await TrackPreferenceStore.readAllForActiveScope();
      expect(rows, hasLength(1));
      expect((rows.single.choice.audioLanguage, rows.single.choice.subtitleLanguage), ('dut', 'dut'));

      // Wissen vanaf de regel van de Pleya Server, zoals een oudere lijst die toonde.
      await TrackPreferenceStore.clearKey('pleya:pleya:acct:show-uuid');
      await nothingLeft();
    });

    test('gekozen voor de nummers bekend waren en de server zwijgt: delen geeft een rij', () async {
      await TrackPreferenceStore.saveAudio(_plexEpisode('e1'), language: 'dut', seriesIds: _numbers);
      await _later();
      await TrackPreferenceStore.saveSubtitle(
        _pleyaEpisode('e2'),
        language: 'en',
        serverAccountId: 'acct',
        ownOnly: true,
      );
      await TrackPreferenceStore.alignShared(_pleyaEpisode('e2'), _numbers, serverAccountId: 'acct', takeOver: false);
      final rows = await TrackPreferenceStore.readAllForActiveScope();
      expect(rows, hasLength(1));
      expect((rows.single.choice.audioLanguage, rows.single.choice.subtitleLanguage), ('dut', 'en'));
      final own = await TrackPreferenceStore.read(_pleyaEpisode('e3'), serverAccountId: 'acct');
      expect((own?.hasAudio, own?.subtitleLanguage), (false, 'en'));
    });

    test('de andere kopie leest haar audiotaal nog voor de nummers bekend zijn', () async {
      await subtitleOnPleyaAfterAudioOnPlex();
      expect((await TrackPreferenceStore.read(_plexEpisode('e3')))?.audioLanguage, 'dut');
    });

    test('een latere keuze op de andere kopie: weer een rij zodra de Pleya Server afspeelt', () async {
      await subtitleOnPleyaAfterAudioOnPlex();
      await _later();
      await TrackPreferenceStore.saveSubtitle(_plexEpisode('e3'), language: 'fr', seriesIds: _numbers);
      // Tot dan staat wat op de Pleya Server gekozen is er nog apart.
      expect(await TrackPreferenceStore.readAllForActiveScope(), hasLength(2));
      await TrackPreferenceStore.alignShared(
        _pleyaEpisode('e4'),
        _numbers,
        serverAccountId: 'acct',
        serverChoice: const TrackLanguageChoice(audioLanguage: 'en', subtitleLanguage: 'en', updatedAt: 0),
      );
      final rows = await TrackPreferenceStore.readAllForActiveScope();
      expect(rows, hasLength(1));
      expect((rows.single.choice.audioLanguage, rows.single.choice.subtitleLanguage), ('dut', 'fr'));
    });

    Future<void> onPleya({String? audio, String? subtitle}) async {
      await _later();
      if (audio != null) {
        await TrackPreferenceStore.saveAudio(
          _pleyaEpisode('e2'),
          language: audio,
          serverAccountId: 'acct',
          seriesIds: _numbers,
          ownOnly: true,
        );
      } else {
        await TrackPreferenceStore.saveSubtitle(
          _pleyaEpisode('e2'),
          language: subtitle,
          serverAccountId: 'acct',
          seriesIds: _numbers,
          ownOnly: true,
        );
      }
    }

    Future<void> oneRowThatClears(String audio, String subtitle) async {
      final rows = await TrackPreferenceStore.readAllForActiveScope();
      expect(rows, hasLength(1));
      expect((rows.single.choice.audioLanguage, rows.single.choice.subtitleLanguage), (audio, subtitle));
      await TrackPreferenceStore.clearKey(rows.single.key);
      await nothingLeft();
    }

    test('een tweede keuze op Pleya Server, een andere audiotaal: een rij, en wissen haalt alles weg', () async {
      await subtitleOnPleyaAfterAudioOnPlex();
      await onPleya(audio: 'ger');
      await oneRowThatClears('ger', 'en');
    });

    test('een tweede keuze op Pleya Server, een andere ondertitel: de andere kopie houdt haar audiotaal', () async {
      await subtitleOnPleyaAfterAudioOnPlex();
      await onPleya(subtitle: 'fr');
      expect((await TrackPreferenceStore.read(_plexEpisode('e3')))?.audioLanguage, 'dut');
      await oneRowThatClears('dut', 'fr');
    });

    test('is de eigen regel van de Pleya Server volledig, dan gaat de andere kopie nog steeds mee', () async {
      await subtitleOnPleyaAfterAudioOnPlex();
      await onPleya(audio: 'dut');
      await onPleya(subtitle: 'fr');
      expect((await TrackPreferenceStore.read(_plexEpisode('e3')))?.audioLanguage, 'dut');
      await oneRowThatClears('dut', 'fr');
    });

    test('gekozen op Pleya Server voor de nummers bekend waren: de andere kopie leest haar taal nog', () async {
      await TrackPreferenceStore.saveAudio(_plexEpisode('e1'), language: 'dut', seriesIds: _numbers);
      await _later();
      await TrackPreferenceStore.saveSubtitle(
        _pleyaEpisode('e2'),
        language: 'en',
        serverAccountId: 'acct',
        ownOnly: true,
      );
      await TrackPreferenceStore.alignShared(_pleyaEpisode('e2'), _numbers, serverAccountId: 'acct', takeOver: false);
      expect((await TrackPreferenceStore.read(_plexEpisode('e3')))?.audioLanguage, 'dut');
      await oneRowThatClears('dut', 'en');
    });

    test('twee series met dezelfde talen blijven twee rijen, en wissen raakt de andere niet', () async {
      await subtitleOnPleyaAfterAudioOnPlex();
      await _later();
      final other = MediaItem(
        id: 'x1',
        backend: MediaBackend.plex,
        kind: MediaKind.episode,
        serverId: 'plex',
        grandparentId: '9000',
        grandparentTitle: 'Een andere serie',
        grandparentGuid: 'plex://show/000000000000000000000001',
      );
      await TrackPreferenceStore.saveAudio(other, language: 'dut');
      await TrackPreferenceStore.saveSubtitle(other, language: 'en');
      final rows = await TrackPreferenceStore.readAllForActiveScope();
      expect(rows, hasLength(2));
      await TrackPreferenceStore.clearKey(rows.last.key);
      expect(await TrackPreferenceStore.readAllForActiveScope(), hasLength(1));
    });
  });
}
