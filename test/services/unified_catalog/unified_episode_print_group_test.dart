/// Three servers and one mark: which copies it reaches when provider numbers
/// and running times do not say the same (DEC-XXX "De afdruk van een seizoen",
/// punt 1). A number always outranks a running time. Found in review; the
/// helpers are those of `unified_episode_match_test.dart`.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/media/unified/canonical_media_identity.dart';
import 'package:pleya/media/unified/source_coverage_state.dart';
import 'package:pleya/media/unified/unified_media_source.dart';
import 'package:pleya/media/unified/unified_route_context.dart';
import 'package:pleya/services/unified_catalog/unified_title_playback.dart';
import 'package:pleya/utils/external_ids.dart';

class _Server implements MediaServerClient {
  _Server(this.episodes, {this.failing = false});
  final List<MediaItem> episodes;
  final bool failing;

  @override
  Future<List<MediaItem>> fetchPlayableDescendants(String parentId) async =>
      failing ? throw StateError('down') : episodes;

  @override
  Future<List<MediaItem>> fetchChildren(String parentId) async => [
    for (final n in {for (final e in episodes) e.parentIndex!}) _season(parentId, n),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

MediaItem _show(String server) =>
    MediaItem(id: server, backend: MediaBackend.plex, kind: MediaKind.show, title: 'X', serverId: server);

MediaItem _season(String show, int n) => MediaItem(
  id: '$show-s$n',
  backend: MediaBackend.plex,
  kind: MediaKind.season,
  parentId: show,
  index: n,
  serverId: show,
);

/// [name] is the real episode, [tmdb] its own number where Plex (`Guid`) and
/// Jellyfin (`ProviderIds`) put it.
MediaItem _ep(
  String server,
  int season,
  int? number,
  String name, {
  String? aired,
  int minutes = 45,
  int? viewed,
  int? offsetMin,
  int? tmdb,
  int? end,
}) => MediaItem(
  id: '$server:$name',
  backend: server == 'plex' ? MediaBackend.plex : MediaBackend.jellyfin,
  kind: MediaKind.episode,
  title: name,
  grandparentId: server,
  parentId: '$server-s$season',
  parentIndex: season,
  index: number,
  serverId: server,
  originallyAvailableAt: aired,
  durationMs: minutes * 60000,
  viewCount: viewed,
  viewOffsetMs: offsetMin == null ? null : offsetMin * 60000,
  raw: {
    if (tmdb != null && server == 'plex')
      'Guid': [
        {'id': 'tmdb://$tmdb'},
      ],
    if (tmdb != null && server != 'plex') 'ProviderIds': {'Tmdb': '$tmdb'},
    'IndexNumberEnd': ?end,
  },
);

UnifiedTitlePlayback _title(
  String chosen, {
  required List<MediaItem> plex,
  required List<MediaItem> jf,
  List<MediaItem>? third,
  bool plexFails = false,
}) {
  final sources = [
    for (final s in [chosen, chosen == 'plex' ? 'jf' : 'plex', if (third != null) 'third'])
      UnifiedMediaSource.fromItem(_show(s), externalIds: const ExternalIds(tvdb: 1)),
  ];
  final clients = <String, MediaServerClient>{
    'plex': _Server(plex, failing: plexFails),
    'jf': _Server(jf),
    'third': _Server(third ?? const []),
  };
  return UnifiedTitlePlayback(
    routeContext: UnifiedMediaRouteContext(
      groupId: 'g',
      identity: CanonicalMediaIdentity.show(title: 'X'),
      sourceKey: sources.first.sourceKey,
      pageSourceKey: sources.first.sourceKey,
      titleSources: sources,
      availableSourceKeys: [for (final s in sources) s.sourceKey],
      coverage: SourceCoverageState.none,
      intent: UnifiedActivationIntent.details,
    ),
    sources: sources,
    gate: UnifiedSourceGate(
      clientFor: (id) => clients[id.value],
      isOnline: (_) => true,
      isAuthRejected: (_) => false,
      isVisible: (_) => true,
      isOwn: (_) => true,
      hiddenLibraryKeys: () => const {},
      isRestrictedProfile: () async => false,
    ),
  );
}

Future<List<String>> _written(UnifiedTitlePlayback title, MediaItem item) async => [
  for (final c in await title.copiesOf(item)) c.id,
];

const _minutes = [52, 47, 58, 44, 61, 49];

/// Episode [n] with the numbers a server knows of it.
MediaItem _known(String server, int n, {int? tmdb, String? imdb, List<int> minutes = _minutes}) =>
    _ep(server, 1, n, 'e$n', minutes: minutes[n - 1]).copyWith(
      raw: server == 'plex'
          ? {
              'Guid': [
                if (tmdb != null) {'id': 'tmdb://$tmdb'},
                if (imdb != null) {'id': 'imdb://$imdb'},
              ],
            }
          : {
              'ProviderIds': {'Tmdb': ?tmdb?.toString(), 'Imdb': ?imdb},
            },
    );

void main() {
  test('a copy proven on a number goes before one that only runs as long', () async {
    // Plex knows tmdb, the second server only imdb, the third both. The second
    // runs as long as Plex, and its imdb says it is not what the third has.
    final plex = [for (var n = 1; n <= 6; n++) _known('plex', n, tmdb: n)];
    final jf = [for (var n = 1; n <= 6; n++) _known('jf', n, imdb: n == 3 ? 'tt99' : null)];
    final third = [for (var n = 1; n <= 6; n++) _known('third', n, tmdb: n, imdb: n == 3 ? 'tt3' : null)];
    expect(await _written(_title('plex', plex: plex, jf: jf, third: third), plex[2]), ['third:e3']);
  });

  test('running times that contradict each other cost no proven copy its place', () async {
    // Plex knows tmdb and imdb, the second server tmdb, the third imdb: both
    // proven. On the third, 3 and 4 run as each other's.
    const swapped = [52, 47, 44, 58, 61, 49];
    final plex = [for (var n = 1; n <= 6; n++) _known('plex', n, tmdb: n, imdb: 'tt$n')];
    final jf = [for (var n = 1; n <= 6; n++) _known('jf', n, tmdb: n)];
    final third = [for (var n = 1; n <= 6; n++) _known('third', n, imdb: 'tt$n', minutes: swapped)];
    expect(await _written(_title('plex', plex: plex, jf: jf, third: third), plex[2]), ['jf:e3', 'third:e3']);
  });

  test('without numbers the running times do decide who shares the mark', () async {
    const swapped = [52, 47, 44, 58, 61, 49];
    final plex = [for (var n = 1; n <= 6; n++) _known('plex', n)];
    final jf = [for (var n = 1; n <= 6; n++) _known('jf', n)];
    final third = [for (var n = 1; n <= 6; n++) _known('third', n, minutes: swapped)];
    expect(await _written(_title('plex', plex: plex, jf: jf, third: third), plex[2]), ['jf:e3']);
    expect(await _written(_title('plex', plex: plex, jf: jf, third: third), plex[0]), ['jf:e1', 'third:e1']);
  });
}
