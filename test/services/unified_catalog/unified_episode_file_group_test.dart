/// Three servers and one mark: which copies it reaches when a provider number
/// and a file do not say the same (DEC-XXX "Hetzelfde bestand is dezelfde
/// aflevering"). A number always outranks a file. Found in review; the helpers
/// are those of `unified_episode_match_test.dart`.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_part.dart';
import 'package:pleya/media/media_server_client.dart';
import 'package:pleya/media/media_version.dart';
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

MediaItem _sized(MediaItem item, int bytes) => item.copyWith(
  mediaVersions: [
    MediaVersion(
      id: 'v',
      parts: [MediaPart(id: 'p', sizeBytes: bytes)],
    ),
  ],
);

MediaItem _withIds(MediaItem item, {int? tmdb, String? imdb}) => item.copyWith(
  raw: item.backend == MediaBackend.plex
      ? {
          'Guid': [
            if (tmdb != null) {'id': 'tmdb://$tmdb'},
          ],
        }
      : {
          'ProviderIds': {'Tmdb': ?tmdb?.toString(), 'Imdb': ?imdb},
        },
);

void main() {
  // Plex knows tmdb, the second server only imdb, the third both. The second
  // holds the same file as Plex, and its imdb says it is not what the third has.
  List<MediaItem> second({required bool sameFile}) => [
    for (var n = 1; n <= 3; n++)
      _sized(_withIds(_ep('jf', 1, n, 'e$n'), imdb: 'tt9$n'), sameFile ? 1000 + n : 5000 + n),
  ];
  final plex = [for (var n = 1; n <= 3; n++) _sized(_withIds(_ep('plex', 1, n, 'e$n'), tmdb: n), 1000 + n)];
  final third = [for (var n = 1; n <= 3; n++) _withIds(_ep('third', 1, n, 'e$n'), tmdb: n, imdb: 'tt$n')];

  test('a copy proven on a number goes before one that is the same file', () async {
    final title = _title('plex', plex: plex, jf: second(sameFile: true), third: third);
    expect(await _written(title, plex[1]), ['third:e2']);
  });

  test('the same file goes before a copy nothing is known of', () async {
    // The third knows only imdb now: unknown to Plex, and not what the second has.
    final loose = [for (var n = 1; n <= 3; n++) _withIds(_ep('third', 1, n, 'e$n'), imdb: 'tt$n')];
    final swapped = _title(
      'plex',
      plex: plex,
      jf: loose.map((e) => e.copyWith(id: 'jf:${e.title}', serverId: 'jf')).toList(),
      third: second(sameFile: true).map((e) => e.copyWith(id: 'third:${e.title}', serverId: 'third')).toList(),
    );
    expect(await _written(swapped, plex[1]), ['third:e2']);
    // Without the file the source order decides, as before.
    final plain = _title(
      'plex',
      plex: plex,
      jf: loose.map((e) => e.copyWith(id: 'jf:${e.title}', serverId: 'jf')).toList(),
      third: second(sameFile: false).map((e) => e.copyWith(id: 'third:${e.title}', serverId: 'third')).toList(),
    );
    expect(await _written(plain, plex[1]), ['jf:e2']);
  });
}
