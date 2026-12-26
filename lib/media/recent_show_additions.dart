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

import 'package:collection/collection.dart';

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
/// Only the first [limit] series are resolved: a show that is itself in the
/// list is used as is, the others are asked of [fetchSeries] in one call. The
/// caller passes what its row can show plus a small margin, so a dozen cards
/// never cost fifty reads. A series that cannot be loaded is left out and the
/// failure logged with [serverLabel]: a short row is better than an empty one.
/// Nothing at all for a list that does name series is a failure, and thrown.
///
/// [newestSeries] are series the server gave by themselves. All of them are in
/// the answer, on the date they arrived when [additions] has no newer one.
///
/// Leave hidden libraries out of both lists before calling: a hidden series
/// would otherwise take a slot and a read.
Future<List<MediaItem>> seriesByLatestAddition(
  List<MediaItem> additions, {
  required Future<List<MediaItem>> Function(List<String> seriesIds) fetchSeries,
  required String serverLabel,
  List<MediaItem> newestSeries = const [],
  int limit = 50,
}) async {
  final latest = latestAdditionPerSeries(additions);
  final wanted = latest.keys.take(limit).toList();
  final listed = <String, MediaItem>{
    for (final item in [...newestSeries, ...additions])
      if (item.kind == MediaKind.show) item.id: item,
  };

  final toFetch = wanted.where((id) => !listed.containsKey(id)).toList();
  Object failure = StateError('$serverLabel has none of the series it named');
  if (toFetch.isNotEmpty) {
    try {
      for (final series in await fetchSeries(toFetch)) {
        if (series.kind == MediaKind.show) listed[series.id] = series;
      }
    } catch (e, st) {
      appLogger.w(
        'Recently added series: loading ${toFetch.length} series from $serverLabel failed',
        error: e,
        stackTrace: st,
      );
      failure = e;
    }
  }

  final series = [
    for (final id in {...wanted, for (final item in newestSeries) item.id})
      if (listed[id] case final item?) latest[id] == null ? item : item.copyWith(lastContentAddedAt: latest[id]),
  ];
  if (series.isEmpty && wanted.isNotEmpty) throw failure;
  mergeSort(
    series,
    compare: (a, b) => (b.lastContentAddedAt ?? b.addedAt ?? 0).compareTo(a.lastContentAddedAt ?? a.addedAt ?? 0),
  );
  return series;
}

/// [ids] read one at a time through [fetchOne], in parallel. A series that
/// cannot be read is logged with [serverLabel] and left out: one missing card
/// is better than none. When every read failed, this throws.
Future<List<MediaItem>> loadSeriesOneByOne(
  List<String> ids, {
  required Future<MediaItem?> Function(String seriesId) fetchOne,
  required String serverLabel,
}) async {
  Object? lastError;
  var failed = 0;
  final loaded = await Future.wait(
    ids.map((id) async {
      try {
        return await fetchOne(id);
      } catch (e, st) {
        appLogger.w('Recently added series: loading series $id from $serverLabel failed', error: e, stackTrace: st);
        lastError = e;
        failed++;
        return null;
      }
    }),
  );
  if (ids.isNotEmpty && failed == ids.length) throw lastError!;
  return loaded.nonNulls.toList();
}
