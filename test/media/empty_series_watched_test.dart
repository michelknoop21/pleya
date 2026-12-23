import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/media/ids.dart';
import 'package:pleya/media/library_query.dart';
import 'package:pleya/media/media_backend.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/unified/source_row_descriptor.dart' as shared;
import 'package:pleya/media/unified/unified_media_source.dart';
import 'package:pleya/models/pleya_server/pleya_wire_library.dart';
import 'package:pleya/services/jellyfin_mappers.dart';
import 'package:pleya/services/local_library/local_library_query.dart';
import 'package:pleya/services/plex_mappers.dart';
import 'package:pleya/services/pleya_server_mappers.dart';
import 'package:pleya/theme/mono_theme.dart';
import 'package:pleya/widgets/tv/tv_source_row_descriptor.dart' as tv;
import 'package:pleya/widgets/watched_indicator.dart';

/// Nothing of nothing is not "watched": a series whose files are gone, or that
/// only holds bonus material, must not carry the tick.
MediaItem _item(MediaBackend backend, MediaKind kind, {int? leaves, int? viewed, int? plays}) => MediaItem(
  id: 'x',
  backend: backend,
  kind: kind,
  title: 'X',
  leafCount: leaves,
  viewedLeafCount: viewed,
  viewCount: plays,
  serverId: 's1',
);

MediaItem _plex(MediaKind kind, int total, int viewed) => PlexMappers.mediaItemFromJson({
  'ratingKey': '1',
  'type': kind.id,
  'title': 'X',
  'leafCount': total,
  'viewedLeafCount': viewed,
  if (viewed >= total) 'viewCount': 1,
}, serverId: ServerId('s1'));

MediaItem _jellyfin(MediaKind kind, int total, int viewed) => JellyfinMappers.mediaItem(
  {
    'Id': '1',
    'Name': 'X',
    'Type': kind == MediaKind.show ? 'Series' : 'Season',
    'RecursiveItemCount': total,
    'UserData': {'UnplayedItemCount': total - viewed, 'Played': viewed >= total},
  },
  serverId: ServerId('s1'),
  absolutizer: null,
)!;

MediaItem _pleya(MediaKind kind, int total, int viewed) => PleyaServerMappers.mediaItem(
  PleyaItem.fromJson({
    'id': '1',
    'library_id': 'l1',
    'kind': kind.id,
    'title': 'X',
    'added_at': '2026-12-01T00:00:00Z',
    'updated_at': '2026-12-01T00:00:00Z',
    'child_count': total,
    'episode_count': total,
    'watched_episode_count': viewed,
  }),
  serverId: 's1',
);

MediaItem _local(MediaKind kind, int total, int viewed) =>
    _item(MediaBackend.local, kind, leaves: total, viewed: viewed, plays: viewed >= total ? 1 : null);

void main() {
  const mappers = {
    MediaBackend.plex: _plex,
    MediaBackend.jellyfin: _jellyfin,
    MediaBackend.pleyaServer: _pleya,
    MediaBackend.local: _local,
  };

  test('every backend is covered', () => expect(mappers.keys.toSet(), MediaBackend.values.toSet()));

  for (final MapEntry(key: backend, value: map) in mappers.entries) {
    for (final kind in [MediaKind.show, MediaKind.season]) {
      test('${backend.name} ${kind.name}: 0 of 0 is not watched, 2 of 2 is', () {
        final empty = map(kind, 0, 0);
        expect((empty.backend, empty.kind, empty.leafCount, empty.viewedLeafCount), (backend, kind, 0, 0));
        expect(empty.isWatched, isFalse);
        expect(empty.isUnwatchedOrInProgress, isTrue);
        expect(empty.isPartiallyWatched, isFalse);
        expect(empty.unwatchedCount, 0);
        expect(empty.withWatchedFlag(true).isWatched, isFalse);

        expect(map(kind, 2, 1).isWatched, isFalse);
        expect(map(kind, 2, 2).isWatched, isTrue);
      });
    }
  }

  test('an empty container without a watched count does not fall back to its play count', () {
    expect(_item(MediaBackend.plex, MediaKind.show, leaves: 0, plays: 3).isWatched, isFalse);
    expect(_item(MediaBackend.jellyfin, MediaKind.collection, leaves: 0, viewed: 0, plays: 1).isWatched, isFalse);
  });

  test('a movie keeps following its play count', () {
    expect(_item(MediaBackend.jellyfin, MediaKind.movie, leaves: 0, viewed: 0, plays: 1).isWatched, isTrue);
    expect(_item(MediaBackend.jellyfin, MediaKind.movie, leaves: 0, viewed: 0, plays: 0).isWatched, isFalse);
  });

  test('offline library: empty and half-watched series are unwatched', () {
    final empty = _jellyfin(MediaKind.show, 0, 0);
    final half = _item(MediaBackend.plex, MediaKind.show, leaves: 2, viewed: 1, plays: 4);
    final done = _plex(MediaKind.show, 2, 2);
    for (final (item, watched) in [(empty, false), (half, false), (done, true)]) {
      expect(queryLocalLibrary([item], const LibraryQuery(includeWatched: false)), hasLength(watched ? 0 : 1));
      expect(queryLocalLibrary([item], const LibraryQuery(watchedOnly: true)), hasLength(watched ? 1 : 0));
    }
  });

  test('source rows: an empty series is not labelled watched', () {
    for (final (item, watched) in [(_jellyfin(MediaKind.show, 0, 0), false), (_plex(MediaKind.show, 2, 2), true)]) {
      final source = UnifiedMediaSource.fromItem(item);
      final matcher = watched ? isNotNull : isNull;
      expect(shared.describeSource(source, showBackend: false).progressLabel, matcher);
      expect(tv.describeSource(source, showBackend: false).progressLabel, matcher);
    }
  });

  testWidgets('poster: no tick and no count on an empty series or season', (tester) async {
    Future<void> pump(MediaItem item) => tester.pumpWidget(
      MaterialApp(
        theme: monoTheme(dark: true),
        home: SizedBox(width: 200, height: 300, child: WatchedIndicator(item: item, showUnwatchedCount: true)),
      ),
    );
    for (final kind in [MediaKind.show, MediaKind.season]) {
      await pump(_pleya(kind, 0, 0));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('watched-check')), findsNothing);
      expect(find.byType(Text), findsNothing);

      await pump(_pleya(kind, 2, 2));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('watched-check')), findsOneWidget);
    }
  });
}
