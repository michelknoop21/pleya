/// Series ranked on when content was last added to them, worked out from a
/// server's own recently-added list.
///
/// Plex and Pleya Server have no series-level "last added" query: their
/// recently-added list holds episodes, seasons, movies and new shows mixed,
/// newest first. Folding that list onto the series each entry belongs to gives
/// every series the date of its newest addition, which is what the "Recent
/// toegevoegde series" row and the "Nieuwste aflevering" catalog sort order on.
library;

import 'dart:async';

import '../utils/app_logger.dart';
import 'media_item.dart';
import 'media_kind.dart';

/// The series an entry of a recently-added list belongs to, or null for
/// anything that is not part of a series (a movie, a clip).
///
/// A season hangs directly under its show and an episode under a season, so
/// the show is the season's parent and the episode's grandparent on every
/// backend's mapping.
String? seriesIdOfAddition(MediaItem item) => switch (item.kind) {
  MediaKind.show => item.id,
  MediaKind.season => item.parentId,
  MediaKind.episode => item.grandparentId,
  _ => null,
};

/// Series id to the newest `addedAt` among its entries in [additions], ordered
/// newest first. Entries without an `addedAt` or a series are skipped.
Map<String, int> latestAdditionPerSeries(Iterable<MediaItem> additions) {
  final latest = <String, int>{};
  for (final item in additions) {
    final seriesId = seriesIdOfAddition(item);
    final addedAt = item.addedAt;
    if (seriesId == null || seriesId.isEmpty || addedAt == null) continue;
    final known = latest[seriesId];
    if (known == null || addedAt > known) latest[seriesId] = addedAt;
  }
  final ordered = latest.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  return {for (final entry in ordered) entry.key: entry.value};
}

/// The series in [additions], newest addition first, each with
/// `lastContentAddedAt` set and its own `addedAt` untouched.
///
/// A show that is itself in the list is used as is; the others are loaded one
/// by one through [fetchSeries], at most [maxFetches] of them and in parallel.
/// A series that cannot be loaded is left out and logged with [serverLabel]:
/// one missing card is better than an empty row.
Future<List<MediaItem>> seriesByLatestAddition(
  List<MediaItem> additions, {
  required Future<MediaItem?> Function(String seriesId) fetchSeries,
  required String serverLabel,
  int limit = 50,
  int maxFetches = 20,
}) async {
  final latest = latestAdditionPerSeries(additions);
  final listed = <String, MediaItem>{
    for (final item in additions)
      if (item.kind == MediaKind.show) item.id: item,
  };

  final wanted = latest.keys.take(limit).toList();
  final toFetch = wanted.where((id) => !listed.containsKey(id)).take(maxFetches).toSet();
  final fetched = <String, MediaItem>{};
  await Future.wait(
    toFetch.map((id) async {
      try {
        final series = await fetchSeries(id);
        if (series != null && series.kind == MediaKind.show) fetched[id] = series;
      } catch (e, st) {
        appLogger.w('Recently added series: loading series $id from $serverLabel failed', error: e, stackTrace: st);
      }
    }),
  );

  return [
    for (final id in wanted)
      if ((listed[id] ?? fetched[id]) case final series?) series.copyWith(lastContentAddedAt: latest[id]),
  ];
}
