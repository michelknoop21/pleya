/// The title facts a Pleya Server sends since C-08 wave 2 (S28.3, .4, .7, .9):
/// what the wire model accepts, where the app model puts it, and that the IMDb
/// and TheTVDB numbers change nothing about which titles belong together.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pleya/media/external_rating.dart';
import 'package:pleya/media/library_query.dart';
import 'package:pleya/media/media_identity.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/unified/canonical_media_identity.dart';
import 'package:pleya/media/unified/carried_external_ids.dart';
import 'package:pleya/media/unified/unified_media_group.dart';
import 'package:pleya/media/unified/unified_media_source.dart';
import 'package:pleya/models/pleya_server/pleya_wire.dart';
import 'package:pleya/models/pleya_server/pleya_wire_library.dart';
import 'package:pleya/services/pleya_server_client.dart';
import 'package:pleya/services/pleya_server_mappers.dart';
import 'package:pleya/services/unified_catalog/grouping_service.dart';
import 'package:pleya/services/unified_catalog/identity_resolver.dart';
import 'package:pleya/exceptions/identity_lookup_exceptions.dart';
import 'package:pleya/utils/external_ids.dart';

import 'pleya_fake_server.dart';

Map<String, dynamic> _example(String name) =>
    jsonDecode(File('docs/pleya-protocol/v1/examples/$name.json').readAsStringSync()) as Map<String, dynamic>;

Map<String, dynamic> _title([Map<String, dynamic> more = const {}]) => {
  'id': 'a',
  'kind': 'movie',
  'title': 'Dune',
  'added_at': '2026-06-18T21:34:02Z',
  ...more,
};

MediaItem _mapped(Map<String, dynamic> json, {PleyaItem? parent, PleyaItem? grandparent}) =>
    PleyaServerMappers.mediaItem(PleyaItem.fromJson(json), serverId: 'srv-p', parent: parent, grandparent: grandparent);

void main() {
  group('title facts', () {
    test('the contract example reaches the fields Plex and Jellyfin fill', () {
      final item = _mapped(_example('item_movie_with_provider_facts'));

      expect(item.clearLogoPath, PleyaServerMappers.artworkPath('0198f2b3-4444-7000-8000-000000000023'));
      expect(item.rating, 8.2);
      final score = (item as PleyaServerMediaItem).externalRatings.single;
      expect((score.source, score.label), (ExternalRatingSource.tmdb, '82%'));
      expect(item.userRating, isNull, reason: 'the audience is not the viewer');
      expect(item.studio, 'Village Roadshow Pictures');
      expect(item.tagline, 'Welkom in de echte wereld.');
      expect(item.countries, ['US', 'AU']);
    });

    test('a server that predates the fields gives the item it gave before', () {
      final json = _example('item_movie_with_provider_facts');
      for (final key in ['audience_rating', 'tagline', 'original_title', 'studios', 'countries']) {
        json.remove(key);
      }
      (json['artwork'] as Map).remove('logo_id');
      for (final ids in ['external_ids', 'applied_external_ids']) {
        (json[ids] as Map).remove('imdb');
      }
      final stored = _mapped(json).toJson();

      // Everything this item stored before the fields existed, and no more.
      expect(stored.keys.toSet(), {
        'backend', 'id', 'kind', 'title', 'titleSort', 'summary', 'year', 'contentRating', //
        'thumbPath', 'artPath', 'durationMs', 'addedAt', 'genres', 'directors', 'roles', 'externalRatings', 'reviews',
        'mediaVersions', 'serverId', 'raw',
      });
      expect(stored['externalRatings'], isEmpty);
    });

    test('empty, blank and broken values are unknown and never cost the title', () {
      final broken = <String, List<Object?>>{
        'audience_rating': [
          null,
          'tmdb',
          7.1,
          <String, Object?>{},
          {'value': 0, 'votes': 10, 'source': 'tmdb'},
          {'value': 10.1, 'votes': 10, 'source': 'tmdb'},
          {'value': '7.1', 'votes': 10, 'source': 'tmdb'},
          {'value': 7.1, 'votes': 0, 'source': 'tmdb'},
          {'value': 7.1, 'source': 'tmdb'},
          {'value': 7.1, 'votes': 10},
        ],
        'tagline': [null, '', '  ', 4],
        'studios': [
          null,
          'Studio',
          <Object?>[],
          ['', ' ', 3, null],
        ],
        'countries': [
          null,
          'US',
          <Object?>[],
          ['', 'us', 'USA', 3],
        ],
        'artwork': [
          null,
          'x',
          {'logo_id': ''},
          {'logo_id': 3},
        ],
      };
      final plain = jsonEncode(_mapped(_title()).toJson());
      for (final MapEntry(key: field, value: values) in broken.entries) {
        for (final value in values) {
          expect(jsonEncode(_mapped(_title({field: value})).toJson()), plain, reason: '$field: $value');
        }
      }
    });

    test('good entries survive beside bad ones', () {
      final item = _mapped(
        _title({
          'studios': ['', ' Laika ', 'Focus'],
          'countries': ['nl', 'NL', 9],
        }),
      );
      expect(item.studio, 'Laika');
      expect(item.countries, ['NL']);
    });

    test('a score from a catalogue this build does not know is shown without naming a source', () {
      final item = _mapped(
        _title({
          'audience_rating': {'value': 7, 'votes': 3, 'source': 'letterboxd'},
        }),
      );
      expect(item.rating, 7.0);
      expect((item as PleyaServerMediaItem).externalRatings, isEmpty);
    });

    test('only a movie and a show carry them; a season and an episode show the logo of their show', () {
      const facts = {
        'audience_rating': {'value': 7, 'votes': 3, 'source': 'tmdb'},
        'tagline': 'x',
        'studios': ['x'],
        'countries': ['NL'],
      };
      final show = PleyaItem.fromJson(
        _title({
          'id': 'show',
          'kind': 'show',
          ...facts,
          'artwork': {'logo_id': 'logo-1'},
        }),
      );
      final season = PleyaItem.fromJson(_title({'id': 's1', 'kind': 'season', 'parent_id': 'show', ...facts}));
      final logo = PleyaServerMappers.artworkPath('logo-1');

      expect(PleyaServerMappers.mediaItem(show, serverId: 'srv-p').clearLogoPath, logo);
      final mappedSeason = PleyaServerMappers.mediaItem(season, serverId: 'srv-p', parent: show);
      final episode = _mapped(
        _title({'id': 'e1', 'kind': 'episode', 'parent_id': 's1', ...facts}),
        parent: season,
        grandparent: show,
      );
      for (final item in [mappedSeason, episode]) {
        expect(item.clearLogoPath, logo, reason: '${item.kind}');
        expect((item.rating, item.tagline, item.studio, item.countries), (null, null, null, null));
      }
    });

    test('a logo loads from the artwork route like a poster', () async {
      final server = PleyaFakeServer()..addLibrary(id: 'lib', title: 'Films', kind: 'movies');
      server.addItem(id: 'film', kind: 'movie', title: 'Dune', libraryId: 'lib')['artwork'] = {'logo_id': 'logo-1'};
      final client = server.client();
      addTearDown(client.close);
      await client.refreshCapabilities();

      final detail = (await client.fetchItem('film'))!;
      final listed = (await client.fetchLibraryPagedContent('lib', query: const LibraryQuery())).items.single;

      expect(listed.clearLogoPath, detail.clearLogoPath);
      expect(client.thumbnailUrl(detail.clearLogoPath), 'http://nas.lan:8832/pleya/v1/artwork/logo-1');
    });
  });

  group('IMDb and TheTVDB numbers', () {
    test('are read beside a TMDB number, and a broken one is left out without touching it', () {
      PleyaItem item(Object? ids) => PleyaItem.fromJson(_title({'external_ids': ids}));

      final good = item({'tmdb': 603, 'imdb': 'tt0133093', 'tvdb': 169}).externalIds;
      expect((good.tmdb, good.imdb, good.tvdb), (603, 'tt0133093', 169));

      for (final bad in <Map<String, Object?>>[
        {'tmdb': 603, 'imdb': '0133093', 'tvdb': 0},
        {'tmdb': 603, 'imdb': 133093, 'tvdb': '169'},
        {'tmdb': 603, 'imdb': '', 'tvdb': -1},
        {'tmdb': 603, 'imdb': null, 'tvdb': null},
      ]) {
        final wire = item(bad);
        expect((wire.externalIds.tmdb, wire.externalIds.imdb, wire.externalIds.tvdb), (603, null, null));
        expect(wire.externalIdsReported, isTrue, reason: 'the TMDB number still counts: $bad');
      }
      final alone = item({'tmdb': null, 'imdb': 'tt0133093', 'tvdb': 169});
      expect((alone.externalIds.imdb, alone.externalIds.tvdb), (null, null), reason: 'only beside a TMDB number');
    });

    // The same title read through the real client, on a server from before the
    // applied identity and on one with it. Both sets of numbers carry the copies.
    for (final applied in [false, true]) {
      group(applied ? 'under the applied identity' : 'under the legacy identity', () {
        const ids = {'tmdb': 603, 'imdb': 'tt0133093', 'tvdb': 169};

        Future<PleyaServerClient> connected({Map<String, Object?> numbers = ids}) async {
          final server = PleyaFakeServer()..addLibrary(id: 'lib', title: 'Films', kind: 'movies');
          server.addItem(
            id: 'film',
            kind: 'movie',
            title: 'The Matrix',
            libraryId: 'lib',
            year: 1999,
          )['applied_external_ids'] = numbers;
          server.items['film']!['external_ids'] = numbers;
          final client = PleyaServerClient.create(
            server.connection(),
            httpClientFactory: () => MockClient((request) async {
              final response = await server.handle(request);
              if (!request.url.path.endsWith('/info')) return response;
              final body = jsonDecode(response.body) as Map<String, dynamic>;
              (body['capabilities'] as Map)
                ..['external_id_lookup'] = true
                ..['applied_external_identity'] = applied;
              return http.Response(jsonEncode(body), response.statusCode, headers: response.headers);
            }),
          );
          addTearDown(client.close);
          await client.refreshCapabilities();
          return client;
        }

        Future<List<UnifiedMediaGroup>> grouped(PleyaServerClient client, List<MediaItem> others) async {
          final film = (await client.fetchLibraryPagedContent('lib', query: const LibraryQuery())).items.single;
          final items = [film, ...others];
          final evidence =
              await UnifiedIdentityResolver(
                fetchExternalIds: (serverId, id) =>
                    serverId == film.serverId ? client.fetchExternalIds(id) : Future.value(const ExternalIds()),
                trustStoredIdentity: (item) => item.serverId != film.serverId || client.canUseStoredExternalIds(item),
              ).resolveEvidence([
                for (final item in items)
                  ResolvableItem(
                    item: item,
                    identity: canonicalIdentityOf(item),
                    scope: 'movie',
                    externalIdTarget: (serverId: item.serverId!, targetId: item.id),
                  ),
              ]);
          return groupUnifiedMediaSources([
            for (final (i, item) in items.indexed)
              GroupingCandidate(source: UnifiedMediaSource.fromItem(item), evidence: evidence[i]),
          ]);
        }

        MediaItem plex(String id, List<String> guids) => MediaItem.plex(
          id: id,
          kind: MediaKind.movie,
          title: 'The Matrix',
          year: 1999,
          serverId: 'plex-$id',
          serverName: id,
          raw: {
            'Guid': [
              for (final guid in guids) {'id': guid},
            ],
          },
        );

        test('no way to the unified identity hands them on', () async {
          final client = await connected();
          const tmdbOnly = ExternalIds(tmdb: 603);
          final listed = (await client.fetchLibraryPagedContent('lib', query: const LibraryQuery())).items.single;

          expect(externalIdsCarriedBy(listed, allowLegacyPleya: true), tmdbOnly, reason: 'list');
          expect(await client.fetchExternalIds('film'), tmdbOnly, reason: 'remembered from the list');
          client.debugForgetExternalIds();
          expect(await client.fetchExternalIds('film'), tmdbOnly, reason: 'asked');
          final detail = (await client.fetchItem('film'))!;
          expect(externalIdsCarriedBy(detail, allowLegacyPleya: true), tmdbOnly, reason: 'detail');
          expect(
            externalIdsCarriedBy(MediaItem.fromJson(detail.toJson()), allowLegacyPleya: true),
            tmdbOnly,
            reason: 'stored and read back',
          );
        });

        test('the lookup by number neither asks by them nor accepts a title on them', () async {
          final client = await connected();
          Future<List<MediaItem>> lookUp(ExternalIds ids) =>
              client.findAllByIdentity(MediaIdentity(kind: MediaKind.movie, title: 'The Matrix', externalIds: ids));

          final found = await lookUp(const ExternalIds(tmdb: 603, imdb: 'tt9999999', tvdb: 1));
          expect(externalIdsCarriedBy(found.single, allowLegacyPleya: true), const ExternalIds(tmdb: 603));

          // Another film by TMDB number that shares only the copied numbers.
          // The applied lookup says "cannot tell" where the older one says "no".
          final wrong = lookUp(const ExternalIds(tmdb: 604, imdb: 'tt0133093', tvdb: 169));
          await (applied
              ? expectLater(wrong, throwsA(isA<IdentityLookupUnavailable>()))
              : expectLater(wrong, completion(isEmpty)));
          await expectLater(
            lookUp(const ExternalIds(imdb: 'tt0133093', tvdb: 169)),
            throwsA(isA<IdentityLookupUnsupported>()),
          );
        });

        test('they never join a title to a copy that shares only them', () async {
          for (final guid in ['imdb://tt0133093', 'tvdb://169']) {
            final groups = await grouped(await connected(), [
              plex('a', [guid]),
            ]);
            expect(groups, hasLength(2), reason: '$guid was copied by the server, not proven');
          }
        });

        test('a wrong one never splits a pair the TMDB number proves', () async {
          final groups = await grouped(await connected(numbers: {'tmdb': 603, 'imdb': 'tt9999999', 'tvdb': 1}), [
            plex('a', ['tmdb://603', 'imdb://tt0133093', 'tvdb://169']),
          ]);
          expect(groups.single.sources, hasLength(2));
        });

        test('a wrong one never drags in a third title', () async {
          // The number the server copied belongs to another film on Plex.
          final groups = await grouped(await connected(numbers: {'tmdb': 603, 'imdb': 'tt0234215'}), [
            plex('a', ['tmdb://603', 'imdb://tt0133093']),
            plex('b', ['imdb://tt0234215']),
          ]);
          expect([for (final g in groups) g.sources.length]..sort(), [1, 2]);
        });
      });
    }
  });

  test('an unknown rating source parses to null', () {
    expect(PleyaAudienceRatingSource.tryParse('tmdb'), PleyaAudienceRatingSource.tmdb);
    expect(PleyaAudienceRatingSource.tryParse('imdb'), isNull);
  });
}
