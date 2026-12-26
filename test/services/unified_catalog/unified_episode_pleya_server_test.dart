/// Pleya Server in the episode match between servers (specificatie 9.4c of
/// docs/pleya-protocol-v1.md, hoofdstuk 4 of
/// docs/pleya-server-afleveringsgegevens-venstervoorstel.md).
///
/// The server's file (size and running time) takes part in "the same file is
/// the same episode". Its provider number and air date do not: the server takes
/// them from the place of the episode, the number its provider has at that
/// season and episode number. On a server whose files stand in another order
/// (dvd order) that is the number of another episode, so it may never decide
/// that two rows at one number differ.
///
/// Every Pleya Server row here comes out of the real mapper, from the contract
/// fixtures, so the tests cover the path from the answer to the verdict.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/media/episode_collection.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_part.dart';
import 'package:pleya/media/media_version.dart';
import 'package:pleya/models/pleya_server/pleya_wire_library.dart';
import 'package:pleya/services/pleya_server_mappers.dart';
import 'package:pleya/services/unified_catalog/source_episode_index.dart';

Map<String, dynamic> _fixture(String file) =>
    jsonDecode(File('docs/pleya-protocol/v1/examples/$file').readAsStringSync()) as Map<String, dynamic>;

PleyaItem _seasonItem(int number) => PleyaItem.fromJson({
  'id': 'season-$number',
  'kind': 'season',
  'title': 'Season $number',
  'added_at': '2026-01-04T08:00:00Z',
  'index': number,
  'parent_id': 'show',
});

/// An episode as a server with the fields answers it. [tmdb] is the number the
/// provider has at this place, [size] the bytes of its one file.
MediaItem _server(
  int number, {
  int season = 1,
  int? tmdb,
  String? aired,
  int? size,
  int ms = 1320000,
  String? basis = 'position',
  int files = 1,
  String server = 'zolder',
}) {
  final json = _fixture('item_episode_with_facts.json');
  final version = {
    ...(json['versions'] as List).single as Map<String, dynamic>,
    'id': 'v-$season-$number',
    'duration_ms': ms,
    'size_bytes': size,
    'file_count': files,
  };
  return PleyaServerMappers.mediaItem(
    PleyaItem.fromJson({
      ...json,
      'id': '$server-$season-$number',
      'parent_id': 'season-$season',
      'index': number,
      'duration_ms': ms,
      'episode_external_ids': tmdb == null ? null : {'tmdb': tmdb},
      'air_date': aired,
      'episode_facts_basis': tmdb == null && aired == null ? null : basis,
      'versions': [version],
    }),
    serverId: server,
    parent: _seasonItem(season),
  );
}

/// The same episode as a server that predates the fields answers it: the
/// fixture that has none of them.
MediaItem _oldServer(int number, {int season = 1}) => PleyaServerMappers.mediaItem(
  PleyaItem.fromJson({..._fixture('item_episode.json'), 'id': 'old-$season-$number', 'index': number}),
  serverId: 'old',
  parent: _seasonItem(season),
);

/// A Plex or Jellyfin row, with [tmdb] where that server puts an episode's own
/// number.
MediaItem _other(
  int number, {
  int season = 1,
  int? tmdb,
  String? aired,
  int? size,
  int ms = 1320000,
  MediaBackend backend = MediaBackend.plex,
}) => MediaItem(
  id: '${backend.name}:$season:$number',
  backend: backend,
  kind: MediaKind.episode,
  parentIndex: season,
  index: number,
  serverId: backend.name,
  durationMs: ms,
  originallyAvailableAt: aired,
  mediaVersions: [
    if (size != null)
      MediaVersion(
        id: 'v',
        parts: [MediaPart(id: 'p', sizeBytes: size)],
      ),
  ],
  raw: {
    if (tmdb != null && backend == MediaBackend.plex)
      'Guid': [
        {'id': 'tmdb://$tmdb'},
      ],
    if (tmdb != null && backend == MediaBackend.jellyfin) 'ProviderIds': {'Tmdb': '$tmdb'},
  },
);

EpisodeMatch _at(SourceEpisodes mine, SourceEpisodes theirs, int number, {int season = 1}) {
  final at = (season: season, episode: number);
  return SourceEpisodes.match(mine.at(at)!, mine, theirs.at(at)!, theirs);
}

List<int?> _numbers(Iterable<MediaItem> episodes) => [for (final e in episodes) e.index];

void main() {
  const a = 101, b = 102, c = 103;
  EpisodeCoordinate at(int number) => (season: 1, episode: number);

  test('the mapper gives the rows their season, number, duration and one sized file', () {
    final row = _server(2, tmdb: b, size: 700);
    expect(episodeCoordinateOf(row), at(2));
    expect(row.backend, MediaBackend.pleyaServer);
    expect((row.mediaVersions!.single.parts.single.sizeBytes, row.durationMs), (700, 1320000));
  });

  group('Pleya Server beside a Plex server that carries proof of its own', () {
    // Plex has a number and a date of each episode and the size of its file.
    // The server holds the same two files.
    final plex = SourceEpisodes([
      _other(1, tmdb: a, aired: '2006-11-13', size: 700),
      _other(2, tmdb: b, aired: '2006-11-20', size: 900),
    ]);
    final server = SourceEpisodes([
      _server(1, tmdb: a, aired: '2006-11-13', size: 700),
      _server(2, tmdb: b, aired: '2006-11-20', size: 900),
    ]);

    test('is the same episode on the file, read either way', () {
      for (final number in [1, 2]) {
        expect(_at(server, plex, number), EpisodeMatch.same, reason: '$number');
        expect(_at(plex, server, number), EpisodeMatch.same, reason: '$number');
      }
      expect(_numbers(server.beside(plex)), [1, 2]);
      expect(server.sharedOfSeason(1, plex), isNull);
    });

    test('and it is the file that says so: the rows alone leave it open', () {
      for (final number in [1, 2]) {
        expect(matchEpisodes(server.at(at(number))!, plex.at(at(number))!), EpisodeMatch.unknown);
        expect(
          SourceEpisodes.matchOnProof(server.at(at(number))!, server, plex.at(at(number))!, plex),
          EpisodeMatch.unknown,
        );
      }
    });

    test('leaves what Plex and a third server prove of each other as it was', () {
      // Jellyfin has another episode at number 2, on a number of its own. The
      // server's file is the file of Plex, and nothing ties it to Jellyfin.
      final jellyfin = SourceEpisodes([_other(2, tmdb: c, size: 500, backend: MediaBackend.jellyfin)]);
      expect(_at(plex, jellyfin, 2), EpisodeMatch.different);
      expect(_at(server, plex, 2), EpisodeMatch.same);
      expect(_at(server, jellyfin, 2), EpisodeMatch.unknown);
    });
  });

  // The scenario of the review: the files stand in dvd order. Plex knows that
  // order and gives the file at number 2 the number of what it is (c). The
  // server takes what the provider has at place 2 (b), which Plex holds at 3.
  group('a number from the place that clashes with an equal episode number', () {
    final server = SourceEpisodes([_server(1, tmdb: a), _server(2, tmdb: b), _server(3, tmdb: c)]);
    final plex = SourceEpisodes([_other(1, tmdb: a), _other(2, tmdb: c), _other(3, tmdb: b)]);

    test('never decides different', () {
      for (final number in [2, 3]) {
        final mine = server.at(at(number))!;
        final theirs = plex.at(at(number))!;
        expect(matchEpisodes(mine, theirs), EpisodeMatch.unknown, reason: '$number');
        expect(matchEpisodes(theirs, mine), EpisodeMatch.unknown, reason: '$number');
        expect(SourceEpisodes.matchOnProof(mine, server, theirs, plex), EpisodeMatch.unknown, reason: '$number');
        expect(_at(server, plex, number), EpisodeMatch.unknown, reason: '$number');
        expect(_at(plex, server, number), EpisodeMatch.unknown, reason: '$number');
      }
    });

    test('does not move the episode to the number that carries it on the other server', () {
      // Every episode stays beside its own number, in both directions, and the
      // season is shared whole: a mark on it reaches all three.
      expect(matchEpisodes(server.at(at(2))!, plex.at(at(3))!), EpisodeMatch.unknown);
      expect(_numbers(server.beside(plex)), [1, 2, 3]);
      expect(_numbers(plex.beside(server)), [1, 2, 3]);
      expect(server.sharedOfSeason(1, plex), isNull);
      expect(plex.sharedOfSeason(1, server), isNull);
      expect(server.numberedLike(plex), isTrue);
      expect(plex.numberedLike(server), isTrue);
    });

    test('nor does a date from the place, however far from the date of the other', () {
      final dated = SourceEpisodes([
        _server(1, tmdb: a, aired: '2001-01-01'),
        _server(2, tmdb: b, aired: '2001-01-08'),
      ]);
      final theirs = SourceEpisodes([_other(1, aired: '2015-06-01'), _other(2, aired: '2015-06-08')]);
      expect(airDateOf(dated.at(at(1))!), isNull);
      expect(_at(dated, theirs, 1), EpisodeMatch.unknown);
      expect(_at(theirs, dated, 2), EpisodeMatch.unknown);
      expect(dated.numberedLike(theirs), isTrue);
      expect(theirs.numberedLike(dated), isTrue);
      expect(_numbers(dated.beside(theirs)), [1, 2]);
    });

    test('nor under a basis this build does not know, or none', () {
      for (final basis in ['duration_confirmed', null]) {
        final unknown = SourceEpisodes([_server(2, tmdb: b, aired: '2001-01-08', basis: basis)]);
        final theirs = SourceEpisodes([_other(2, tmdb: c, aired: '2015-06-08'), _other(3, tmdb: b)]);
        expect(_at(unknown, theirs, 2), EpisodeMatch.unknown, reason: '$basis');
        expect(_numbers(unknown.beside(theirs)), [2], reason: '$basis');
      }
    });

    test('and the same file on both servers still makes it the same episode', () {
      final sized = SourceEpisodes([_server(2, tmdb: b, size: 700), _server(3, tmdb: c, size: 900)]);
      final theirs = SourceEpisodes([_other(2, tmdb: c, size: 700), _other(3, tmdb: b, size: 900)]);
      expect(_at(sized, theirs, 2), EpisodeMatch.same);
      expect(_at(theirs, sized, 3), EpisodeMatch.same);
    });

    test('a number from the place that agrees decides nothing either', () {
      // It restates the episode number. Counted as proof it would, between
      // three servers, push away the equal number of the server it differs from.
      expect(matchEpisodes(_server(2, tmdb: b), _other(2, tmdb: b)), EpisodeMatch.unknown);
      expect(matchEpisodes(_server(2, tmdb: b), _server(2, tmdb: b, server: 'kelder')), EpisodeMatch.unknown);
    });
  });

  group('the same file on Pleya Server and another server', () {
    test('is the same episode: the size to the byte, the duration within a second', () {
      for (final backend in [MediaBackend.plex, MediaBackend.jellyfin]) {
        final server = SourceEpisodes([_server(1, size: 1482915840)]);
        final theirs = SourceEpisodes([_other(1, size: 1482915840, ms: 1320900, backend: backend)]);
        expect(_at(server, theirs, 1), EpisodeMatch.same, reason: backend.name);
        expect(_at(theirs, server, 1), EpisodeMatch.same, reason: backend.name);
      }
    });

    test('is the same episode between two Pleya Servers', () {
      final zolder = SourceEpisodes([_server(1, size: 1482915840)]);
      final kelder = SourceEpisodes([_server(1, size: 1482915840, server: 'kelder')]);
      expect(_at(zolder, kelder, 1), EpisodeMatch.same);
    });

    test('is not read from a size a byte off, a duration two seconds off, or no size', () {
      final theirs = SourceEpisodes([_other(1, size: 1482915840)]);
      expect(_at(SourceEpisodes([_server(1, size: 1482915841)]), theirs, 1), EpisodeMatch.unknown);
      expect(_at(SourceEpisodes([_server(1, size: 1482915840, ms: 1322000)]), theirs, 1), EpisodeMatch.unknown);
      expect(_at(SourceEpisodes([_server(1)]), theirs, 1), EpisodeMatch.unknown);
      expect(_at(SourceEpisodes([_server(1, size: 0)]), theirs, 1), EpisodeMatch.unknown);
    });

    test('is not read from a version of several files, whose size is their sum', () {
      final theirs = SourceEpisodes([_other(1, size: 1482915840)]);
      expect(_at(SourceEpisodes([_server(1, size: 1482915840, files: 2)]), theirs, 1), EpisodeMatch.unknown);
    });

    test('is not read where the size stands on two rows of the server', () {
      final server = SourceEpisodes([_server(1, size: 700), _server(2, size: 700)]);
      final theirs = SourceEpisodes([_other(1, size: 700), _other(2, size: 800)]);
      expect(_at(server, theirs, 1), EpisodeMatch.unknown);
    });
  });

  group('a server that predates the fields', () {
    test('sends no number, no date and no size', () {
      final row = _oldServer(9, season: 2);
      expect(episodeNumbersOf(row), isEmpty);
      expect(airDateOf(row), isNull);
      expect(row.mediaVersions!.single.parts.single.sizeBytes, isNull);
    });

    test('is matched on the episode number alone, as before', () {
      final old = SourceEpisodes([_oldServer(1), _oldServer(2)]);
      final plex = SourceEpisodes([
        _other(1, tmdb: a, aired: '2006-11-20', size: 700),
        _other(2, tmdb: b, aired: '2006-11-27', size: 900),
      ]);
      for (final number in [1, 2]) {
        expect(matchEpisodes(old.at(at(number))!, plex.at(at(number))!), EpisodeMatch.unknown);
        expect(_at(old, plex, number), EpisodeMatch.unknown, reason: '$number');
        expect(_at(plex, old, number), EpisodeMatch.unknown, reason: '$number');
      }
      expect(_numbers(old.beside(plex)), [1, 2]);
      expect(_numbers(plex.beside(old)), [1, 2]);
      expect(old.sharedOfSeason(1, plex), isNull);
      expect(old.numberedLike(plex), isTrue);
    });
  });
}
