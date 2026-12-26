/// The audience score and title logo of Pleya Server (C-08) describe a title;
/// they do not decide which server's copy stands for it or starts focused in
/// the picker. Every case runs the real mapper with and without the two fields,
/// next to another server's copy, and expects the same outcome both times.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_role.dart';
import 'package:pleya/media/unified/source_availability.dart';
import 'package:pleya/media/unified/unified_media_source.dart';
import 'package:pleya/models/pleya_server/pleya_wire_library.dart';
import 'package:pleya/services/jellyfin_mappers.dart';
import 'package:pleya/services/pleya_server_mappers.dart';
import 'package:pleya/services/unified_catalog/grouping_service.dart';
import 'package:pleya/services/unified_catalog/unified_activation_coordinator.dart';

MediaItem _pleya({required bool facts, required String name}) {
  final json =
      jsonDecode(File('docs/pleya-protocol/v1/examples/item_movie_with_provider_facts.json').readAsStringSync())
          as Map<String, dynamic>;
  if (!facts) {
    json.remove('audience_rating');
    (json['artwork'] as Map).remove('logo_id');
  }
  return PleyaServerMappers.mediaItem(PleyaItem.fromJson(json), serverId: 'ps', serverName: name);
}

/// A row as Jellyfin answers a list: no genres and no media sources
/// (`_browseFields`).
MediaItem _jellyfinRow(String name, {bool rated = true, bool logo = true}) => JellyfinMappers.mediaItem(
  {
    'Id': 'jf-film',
    'Type': 'Movie',
    'Name': 'The Matrix',
    'Overview': 'A hacker learns the truth.',
    'ProductionYear': 1999,
    'PremiereDate': '1999-03-31T00:00:00.0000000Z',
    'RunTimeTicks': 81600000000,
    'OfficialRating': '16',
    if (rated) 'CommunityRating': 8.2,
    'ImageTags': {'Primary': 'p', if (logo) 'Logo': 'l'},
    'BackdropImageTags': ['b'],
  },
  serverId: ServerId('jf'),
  serverName: name,
  absolutizer: null,
)!;

MediaItem _plex(String name, {bool rated = true}) => MediaItem.plex(
  id: 'px-film',
  kind: MediaKind.movie,
  title: 'The Matrix',
  summary: 'A hacker learns the truth.',
  year: 1999,
  originallyAvailableAt: '1999-03-31',
  contentRating: '16',
  durationMs: 8160000,
  rating: rated ? 8.3 : null,
  genres: const ['Action'],
  directors: const ['Lana Wachowski'],
  roles: const [MediaRole(tag: 'Keanu Reeves')],
  thumbPath: '/thumb',
  artPath: '/art',
  clearLogoPath: '/logo',
  // The same file, so quality ties and the server name would decide.
  mediaVersions: _pleya(facts: false, name: 'x').mediaVersions,
  serverId: 'px',
  serverName: name,
);

UnifiedMediaSource _source(MediaItem item) =>
    UnifiedMediaSource.fromItem(item, availability: SourceAvailability.online);

typedef _Outcome = ({String representative, String? focus});

_Outcome _outcome(MediaItem other, MediaItem pleya) {
  final sources = [_source(other), _source(pleya)];
  String server(String key) => key.split(':').first;
  return (
    representative: server(selectRepresentativeSource(sources)),
    focus: server(selectInitialFocus(rankSources(sources))!),
  );
}

void main() {
  test('the fields under test are really there', () {
    final item = _pleya(facts: true, name: 'P');
    expect([item.rating, item.clearLogoPath], everyElement(isNotNull));
    final old = _pleya(facts: false, name: 'P');
    expect((old.rating, old.clearLogoPath), (null, null));
  });

  // The server name is the last tie-break, so both orders have to hold.
  for (final (pleyaName, order) in [('A', 'first'), ('Z', 'last')]) {
    group('Pleya Server $order by name', () {
      final others = <String, (MediaItem, String)>{
        'a Jellyfin list row': (_jellyfinRow('M'), 'jf'),
        // One field at a time, so neither can move the order on its own.
        'a Jellyfin list row without a logo': (_jellyfinRow('M', logo: false), 'jf'),
        'a Jellyfin list row without a score': (_jellyfinRow('M', rated: false), 'jf'),
        'a complete Plex copy': (_plex('M'), 'px'),
        'a Plex copy without a score': (_plex('M', rated: false), 'px'),
      };
      for (final MapEntry(key: label, value: (other, otherServer)) in others.entries) {
        test('$label keeps its place', () {
          final before = _outcome(other, _pleya(facts: false, name: pleyaName));
          expect(_outcome(other, _pleya(facts: true, name: pleyaName)), before);
          expect(before.representative, otherServer);
        });
      }

      test('a complete Plex copy keeps the first focus in the picker', () {
        expect(_outcome(_plex('M'), _pleya(facts: true, name: pleyaName)).focus, 'px');
      });
    });
  }

  test('a score and logo still count for the servers that always sent them', () {
    MediaItem jellyfin(String id, {required bool full}) => JellyfinMappers.mediaItem(
      {
        'Id': id,
        'Type': 'Movie',
        'Name': 'x',
        if (full) 'CommunityRating': 8.2,
        if (full) 'ImageTags': {'Logo': 'l'},
      },
      serverId: ServerId(id),
      serverName: id,
      absolutizer: null,
    )!;
    expect(_outcome(jellyfin('a', full: false), jellyfin('b', full: true)), (representative: 'b', focus: 'b'));
  });
}
