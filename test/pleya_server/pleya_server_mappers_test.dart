import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/media/episode_collection.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_stream.dart';
import 'package:pleya/models/pleya_server/pleya_wire.dart';
import 'package:pleya/models/pleya_server/pleya_wire_library.dart';
import 'package:pleya/services/pleya_server_mappers.dart';
import 'package:pleya/services/settings_service.dart' show EpisodePosterMode;
import 'package:pleya/utils/media_quality_labels.dart';

/// The mapper is the backend boundary: above it nothing knows Pleya Protocol,
/// below it nothing knows the app's model. These tests read the same fixtures
/// the contract test reads, so a wire change that survives parsing still has to
/// survive translation.
void main() {
  final examples = Directory('docs/pleya-protocol/v1/examples');
  Map<String, dynamic> load(String file) =>
      jsonDecode(File('${examples.path}/$file').readAsStringSync()) as Map<String, dynamic>;

  const serverId = '0198f2a1-7c3e-7b21-9f44-1c2d3e4f5a6b';

  MediaItem mapFixture(String file, {PleyaItem? parent, PleyaItem? grandparent, String? libraryId}) =>
      PleyaServerMappers.mediaItem(
        PleyaItem.fromJson(load(file)),
        serverId: serverId,
        serverName: 'Zolder',
        libraryId: libraryId,
        parent: parent,
        grandparent: grandparent,
      );

  group('libraries', () {
    test('map to the neutral library with their own backend', () {
      final libraries = PleyaLibrary.listFromJson(load('libraries.json'));
      final mapped = [
        for (final l in libraries) PleyaServerMappers.library(l, serverId: serverId, serverName: 'Zolder'),
      ];
      expect(mapped, hasLength(3));
      expect(mapped.every((l) => l.backend == MediaBackend.pleyaServer), isTrue);
      expect(mapped[0].title, 'Films');
      expect(mapped[0].kind, MediaKind.movie);
      expect(mapped[1].kind, MediaKind.show);
      expect(mapped[0].serverId, serverId);
    });

    test('a library of a kind this build does not know maps to unknown, not to a throw', () {
      final library = PleyaLibrary.fromJson(const {
        'id': 'lib-9',
        'title': 'Concerten',
        'kind': 'concerts',
        'item_count': 3,
      });
      expect(PleyaServerMappers.library(library, serverId: serverId).kind, MediaKind.unknown);
    });
  });

  group('a movie', () {
    test('keeps title, year, duration and watch position', () {
      final item = mapFixture('item_movie.json', libraryId: 'lib-1');
      expect(item, isA<PleyaServerMediaItem>());
      expect(item.backend, MediaBackend.pleyaServer);
      expect(item.kind, MediaKind.movie);
      expect(item.title, 'Grease');
      expect(item.year, 1978);
      expect(item.durationMs, 6720000);
      expect(item.viewOffsetMs, 1830000);
      expect(item.viewCount, 0);
      expect(item.libraryId, 'lib-1');
      expect(item.serverId, serverId);
    });

    test('description fields and cast reach the app model', () {
      final item = mapFixture('item_movie.json');
      expect(item.summary, startsWith('Danny en Sandy'));
      expect(item.genres, ['Muziek', 'Romantiek']);
      expect(item.contentRating, 'AL');
      expect(item.directors, ['Randal Kleiser']);
      expect(item.roles!.map((r) => r.tag), ['John Travolta', 'Olivia Newton-John']);
      expect(item.roles!.first.role, 'Danny Zuko');
    });

    test('a person with an unknown role is dropped, a missing list stays null', () {
      final withUnknown = PleyaItem.fromJson({
        'id': 'a',
        'kind': 'movie',
        'title': 'X',
        'added_at': '2026-06-18T21:34:02Z',
        'people': [
          {'name': 'Known', 'role': 'actor'},
          {'name': 'Future', 'role': 'stuntman'},
          {'name': '', 'role': 'actor'},
        ],
      });
      expect(withUnknown.people!.map((p) => p.name), ['Known']);

      final without = PleyaItem.fromJson({
        'id': 'a',
        'kind': 'movie',
        'title': 'X',
        'added_at': '2026-06-18T21:34:02Z',
      });
      expect(without.people, isNull);
      expect(without.summary, isNull);
      expect(without.genres, isNull);
    });

    test('added_at becomes app-standard seconds, not milliseconds', () {
      final item = mapFixture('item_movie.json');
      expect(item.addedAt, DateTime.utc(2026, 6, 18, 21, 34, 2).millisecondsSinceEpoch ~/ 1000);
    });

    test('artwork becomes a path the client can turn back into an id', () {
      final item = mapFixture('item_movie.json');
      expect(item.thumbPath, isNotNull);
      expect(PleyaServerMappers.artworkIdFromPath(item.thumbPath), '0198f2c0-0001-7000-8000-000000000001');
      expect(item.artPath, isNull);
    });

    test('the version carries resolution derived from the video stream', () {
      final version = mapFixture('item_movie.json').mediaVersions!.single;
      expect(version.width, 1920);
      expect(version.height, 1080);
      expect(version.videoResolution, '1080');
      expect(version.videoCodec, 'h264');
      expect(version.container, 'mkv');
    });

    test('streams arrive as video, audio, subtitle with labels filled in', () {
      final streams = mapFixture('item_movie.json').mediaVersions!.single.parts.single.streams;
      expect(streams.map((s) => s.kind), [
        MediaStreamKind.video,
        MediaStreamKind.audio,
        MediaStreamKind.subtitle,
        MediaStreamKind.subtitle,
      ]);
      final audio = streams.firstWhere((s) => s.kind == MediaStreamKind.audio);
      expect(audio.channels, 6);
      expect(audio.selected, isTrue);
      expect(audio.displayTitle, isNotEmpty);
    });

    test('only the external subtitle counts as external', () {
      final subtitles = mapFixture(
        'item_movie.json',
      ).mediaVersions!.single.parts.single.streams.where((s) => s.kind == MediaStreamKind.subtitle).toList();
      expect(subtitles.where((s) => s.isExternal), hasLength(1));
      final external = subtitles.firstWhere((s) => s.isExternal);
      expect(PleyaServerMappers.subtitleIdFromPath(external.sidecarPath), '0198f2b2-0001-7000-8000-000000000001');
      expect(subtitles.firstWhere((s) => !s.isExternal).sidecarPath, isNull);
    });

    test('HDR and Dolby Vision are not guessed from bit depth', () {
      final video = mapFixture(
        'item_movie.json',
      ).mediaVersions!.single.parts.single.streams.firstWhere((s) => s.kind == MediaStreamKind.video);
      expect(video.hdr, isFalse);
      expect(video.dolbyVision, isFalse);
      expect(video.dolbyVisionProfile, isNull);
    });
  });

  group('editions', () {
    test('three cuts become three versions the picker can tell apart', () {
      final versions = mapFixture('item_movie_with_edition.json').mediaVersions!;
      expect(versions.map((v) => v.name), ["Theatrical Cut", "Final Cut", "Director's Cut"]);
      expect(versions.map((v) => v.displayLabel).toSet(), hasLength(3));
    });

    test('a version spanning two files still maps to one part', () {
      final versions = mapFixture('item_movie_with_edition.json').mediaVersions!;
      final multifile = versions.last;
      expect(multifile.parts, hasLength(1));
      expect(multifile.parts.single.id, multifile.id);
    });
  });

  group('shows and episodes', () {
    test('a show keeps its episode counts on the neutral leaf fields', () {
      final show = mapFixture('item_show.json');
      expect(show.kind, MediaKind.show);
      expect(show.childCount, 9);
      expect(show.leafCount, 208);
      expect(show.viewedLeafCount, 41);
      expect(show.mediaVersions, isEmpty);
    });

    test('an episode with its ancestors gets show and season columns', () {
      final season = PleyaItem.fromJson(const {
        'id': '0198f2b0-1111-7000-8000-000000000004',
        'kind': 'season',
        'title': 'Season 2',
        'added_at': '2026-01-04T08:00:00Z',
        'index': 2,
        'parent_id': '0198f2b0-1111-7000-8000-000000000002',
      });
      final show = PleyaItem.fromJson(load('item_show.json'));
      final episode = mapFixture('item_episode.json', parent: season, grandparent: show);
      expect(episode.kind, MediaKind.episode);
      expect(episode.index, 9);
      expect(episode.parentId, season.id);
      expect(episode.parentTitle, 'Season 2');
      expect(episode.parentIndex, 2);
      expect(episode.grandparentId, show.id);
      expect(episode.grandparentTitle, 'How I Met Your Mother');
    });

    test('an episode without a still gets the show backdrop to fall back on', () {
      final showJson = load('item_show.json');
      final show = PleyaItem.fromJson({
        ...showJson,
        'artwork': {
          'poster_id': '0198f2c0-0001-7000-8000-000000000002',
          'backdrop_id': '0198f2c0-0001-7000-8000-000000000003',
        },
      });
      final episode = mapFixture('item_episode.json', grandparent: show);
      expect(episode.thumbPath, isNull);
      expect(episode.grandparentArtPath, PleyaServerMappers.artworkPath('0198f2c0-0001-7000-8000-000000000003'));
      expect(episode.grandparentThumbPath, PleyaServerMappers.artworkPath('0198f2c0-0001-7000-8000-000000000002'));
      expect(episode.rowThumbPath, episode.grandparentArtPath);
      expect(episode.posterThumb(mode: EpisodePosterMode.episodeThumbnail), episode.grandparentArtPath);
      // A show is not an episode: it never borrows a grandparent backdrop.
      expect(mapFixture('item_show.json').grandparentArtPath, isNull);
    });

    test('an episode without ancestors keeps ids and leaves titles empty', () {
      final episode = mapFixture('item_episode.json');
      expect(episode.parentId, '0198f2b0-1111-7000-8000-000000000004');
      expect(episode.parentTitle, isNull);
      expect(episode.grandparentTitle, isNull);
    });

    test('an explicitly unwatched episode stays unwatched despite a historical play count', () {
      final json = load('item_episode.json');
      final state = (json['user_state'] as Map<String, dynamic>);
      final episode = PleyaServerMappers.mediaItem(
        PleyaItem.fromJson({
          ...json,
          'user_state': {...state, 'watched': false, 'position_ms': 0, 'play_count': 2},
        }),
        serverId: serverId,
      );
      expect(episode.isWatched, isFalse);
    });

    test('a watched episode maps play count and the watched flag', () {
      final episode = mapFixture('item_episode.json');
      expect(episode.viewCount, 2);
      expect(episode.isWatched, isTrue);
    });
  });

  group('a page of items', () {
    test('items of an unknown kind never reach the app model', () {
      final json = load('library_items_page.json');
      final raw = (json['items'] as List).cast<Map<String, dynamic>>();
      final page = PleyaItemPage.fromJson({
        ...json,
        'items': [
          ...raw,
          {...raw.first, 'id': 'unknown-1', 'kind': 'concert'},
        ],
      });
      final mapped = PleyaServerMappers.items(page.items, serverId: serverId);
      expect(mapped, hasLength(raw.length));
      expect(mapped.every((item) => item.kind != MediaKind.unknown), isTrue);
    });

    test('ancestors passed in are applied per item, not to the first one only', () {
      final show = PleyaItem.fromJson(load('item_show.json'));
      final season = PleyaItem.fromJson(const {
        'id': '0198f2b0-1111-7000-8000-000000000004',
        'kind': 'season',
        'title': 'Season 2',
        'added_at': '2026-01-04T08:00:00Z',
        'index': 2,
        'parent_id': '0198f2b0-1111-7000-8000-000000000002',
      });
      final episodes = PleyaItemPage.fromJson(load('children_episodes.json')).items;
      final mapped = PleyaServerMappers.items(
        episodes,
        serverId: serverId,
        parents: {season.id: season, show.id: show},
      );
      expect(mapped, isNotEmpty);
      for (final episode in mapped.where((e) => e.kind == MediaKind.episode && e.parentId == season.id)) {
        expect(episode.grandparentTitle, 'How I Met Your Mother');
      }
    });
  });

  group('the artwork and subtitle path prefixes', () {
    test('do not claim a path they did not build', () {
      expect(PleyaServerMappers.artworkIdFromPath('/library/metadata/12345/thumb'), isNull);
      expect(PleyaServerMappers.artworkIdFromPath(null), isNull);
      expect(PleyaServerMappers.artworkIdFromPath('pleya-artwork:'), isNull);
      expect(PleyaServerMappers.subtitleIdFromPath('/Videos/abc/Subtitles/1/Stream.srt'), isNull);
    });

    test('round-trip an id', () {
      expect(PleyaServerMappers.artworkIdFromPath(PleyaServerMappers.artworkPath('art-1')), 'art-1');
      expect(PleyaServerMappers.subtitleIdFromPath(PleyaServerMappers.subtitlePath('sub-1')), 'sub-1');
    });
  });

  // Specificatie 9.4c: seven optional answer fields. `item_episode_with_facts`
  // is `item_episode` plus those fields, so the pair is a server with and a
  // server without them.
  group('episode facts, file size and picture traits', () {
    Map<String, dynamic> facts([Map<String, dynamic> item = const {}, Map<String, dynamic> version = const {}]) {
      final json = load('item_episode_with_facts.json');
      final first = {...(json['versions'] as List).single as Map<String, dynamic>, ...version};
      return {
        ...json,
        ...item,
        'versions': [first],
      };
    }

    MediaItem map(Map<String, dynamic> json) =>
        PleyaServerMappers.mediaItem(PleyaItem.fromJson(json), serverId: serverId, serverName: 'Zolder');

    test('the wire model reads all seven', () {
      final wire = PleyaItem.fromJson(load('item_episode_with_facts.json'));
      expect(wire.episodeExternalIds.tmdb, 62632);
      expect(wire.airDate, '2006-11-20');
      expect(wire.episodeFactsBasis, PleyaEpisodeFactsBasis.position);
      expect(wire.versions.single.sizeBytes, 1482915840);
      expect(wire.versions.single.bitrateBps, 8987000);
      expect(wire.versions.single.videoStreams.single.colorTransfer, 'smpte2084');
      expect(wire.versions.single.videoStreams.single.doviProfile, 8);
    });

    test('a number and a date from the place are read and not carried as proof of the episode', () {
      // The episode match reads both as proof, also against an equal episode
      // number, which a fact from the place may never be.
      final episode = mapFixture('item_episode_with_facts.json');
      expect(episode.raw, {'favorite': false});
      expect(episodeNumbersOf(episode), isEmpty);
      expect(episode.originallyAvailableAt, isNull);
      expect(airDateOf(episode), isNull);
    });

    test('a basis this build does not know, or none, weighs as the place', () {
      for (final basis in ['duration_confirmed', null]) {
        final wire = PleyaItem.fromJson(facts({'episode_facts_basis': basis}));
        expect(wire.episodeFactsBasis, isNull, reason: '$basis');
        expect(wire.episodeExternalIds.tmdb, 62632, reason: '$basis');
        final episode = map(facts({'episode_facts_basis': basis}));
        expect(episodeNumbersOf(episode), isEmpty, reason: '$basis');
        expect(airDateOf(episode), isNull, reason: '$basis');
      }
      expect(episodeNumbersOf(map(facts()..remove('episode_facts_basis'))), isEmpty);
    });

    test('only an episode carries them, and a broken value is no value', () {
      final movie = PleyaItem.fromJson(facts({'kind': 'movie'}));
      expect((movie.episodeExternalIds.isEmpty, movie.airDate), (true, null));
      for (final broken in [
        {'tmdb': 0},
        {'tmdb': '62632'},
        'x',
      ]) {
        final wire = PleyaItem.fromJson(facts({'episode_external_ids': broken}));
        expect(wire.episodeExternalIds.isEmpty, isTrue, reason: '$broken');
      }
      expect(PleyaItem.fromJson(facts({'air_date': '2006-02-30'})).airDate, isNull);
      expect(PleyaItem.fromJson(facts({'air_date': '2006-11-20T00:00:00Z'})).airDate, isNull);
      expect(PleyaItem.fromJson(facts({'air_date': 20061120})).airDate, isNull);
    });

    test('size and bitrate land where Plex and Jellyfin put theirs', () {
      final version = mapFixture('item_episode_with_facts.json').mediaVersions!.single;
      expect(version.parts.single.sizeBytes, 1482915840);
      expect(version.parts.single.durationMs, 1320000);
      expect(version.bitrate, 8987);
    });

    test('null and zero are unknown, and so is the sum over several files', () {
      for (final unknown in [null, 0, -1]) {
        final version = map(facts(const {}, {'size_bytes': unknown, 'bitrate_bps': unknown})).mediaVersions!.single;
        expect(version.parts.single.sizeBytes, isNull, reason: '$unknown');
        expect(version.bitrate, isNull, reason: '$unknown');
      }
      expect(map(facts(const {}, {'file_count': 2})).mediaVersions!.single.parts.single.sizeBytes, isNull);
    });

    test('HDR and Dolby Vision come from the transfer and the profile', () {
      MediaStream video(Map<String, dynamic> stream) {
        final json = facts();
        final version = (json['versions'] as List).single as Map<String, dynamic>;
        final first = {...(version['video_streams'] as List).single as Map<String, dynamic>, ...stream};
        return map({
          ...json,
          'versions': [
            {
              ...version,
              'video_streams': [first],
            },
          ],
        }).mediaVersions!.single.parts.single.streams.firstWhere((s) => s.kind == MediaStreamKind.video);
      }

      final fixture = video(const {});
      expect((fixture.hdr, fixture.dolbyVision, fixture.dolbyVisionProfile), (true, true, 8));
      final hdr10 = video(const {'dovi_profile': null});
      expect((hdr10.hdr, hdr10.dolbyVision, hdr10.dolbyVisionProfile), (true, false, null));
      expect(video(const {'dovi_profile': null, 'color_transfer': 'arib-std-b67'}).hdr, isTrue);
      final sdr = video(const {'dovi_profile': null, 'color_transfer': 'bt709'});
      expect((sdr.hdr, sdr.dolbyVision), (false, false));
      expect(video(const {'dovi_profile': null, 'color_transfer': 'SMPTE2084'}).hdr, isTrue);
      // A wide gamut is not a high range: these two transfers are SDR, as the
      // server's own planner has it.
      for (final transfer in ['bt2020-10', 'bt2020-12']) {
        final wide = video({'dovi_profile': null, 'color_transfer': transfer});
        expect((wide.hdr, wide.dolbyVision), (false, false), reason: transfer);
        final labels = buildMediaQualityLabels(
          map(
            facts(const {}, {
              'video_streams': [
                {
                  'id': 'v',
                  'index': 0,
                  'codec': 'hevc',
                  'width': 3840,
                  'height': 2160,
                  'bit_depth': 10,
                  'color_transfer': transfer,
                },
              ],
            }),
          ),
          audio: false,
        );
        expect(labels, ['4K'], reason: transfer);
      }
      // Dolby Vision profile 5 carries no transfer of its own and is HDR.
      final profile5 = video(const {'dovi_profile': 5, 'color_transfer': null});
      expect((profile5.hdr, profile5.dolbyVision, profile5.dolbyVisionProfile), (true, true, 5));
      final noProfile = video(const {'dovi_profile': 0, 'color_transfer': 'bt709'});
      expect((noProfile.hdr, noProfile.dolbyVision, noProfile.dolbyVisionProfile), (false, false, null));
      // Ten bits without a transfer is not an HDR verdict.
      final unknown = video(const {'dovi_profile': null, 'color_transfer': null});
      expect((unknown.hdr, unknown.dolbyVision), (false, false));
      expect(buildMediaQualityLabels(mapFixture('item_episode_with_facts.json'), audio: false), ['4K', 'DV P8']);
    });

    test('a server without the fields maps exactly as before', () {
      final wire = PleyaItem.fromJson(load('item_episode.json'));
      expect(wire.episodeExternalIds.isEmpty, isTrue);
      expect((wire.airDate, wire.episodeFactsBasis), (null, null));
      expect((wire.versions.single.sizeBytes, wire.versions.single.bitrateBps), (null, null));

      final episode = mapFixture('item_episode.json');
      expect(episode.raw, {'favorite': false});
      expect(episode.originallyAvailableAt, isNull);
      expect(episode.mediaVersions!.single.toJson(), {
        'id': '0198f2b1-2222-7000-8000-000000000003',
        'container': 'mkv',
        'parts': [
          {'id': '0198f2b1-2222-7000-8000-000000000003', 'container': 'mkv', 'durationMs': 1320000},
        ],
      });
      // The same answer with the seven fields taken out again is that item.
      final stripped = facts()
        ..remove('episode_external_ids')
        ..remove('air_date')
        ..remove('episode_facts_basis');
      final version = Map<String, dynamic>.of((stripped['versions'] as List).single as Map<String, dynamic>)
        ..remove('size_bytes')
        ..remove('bitrate_bps')
        ..['video_streams'] = <Object>[];
      final old = map({
        ...stripped,
        'versions': [version],
        'user_state': load('item_episode.json')['user_state'],
      });
      expect(old.toJson(), episode.toJson());
    });
  });
}
