import '../utils/title_normalizer.dart';
import 'media_item.dart';
import 'media_sort.dart';

/// Sorting the loaded items of a hub ("see all") on the client.
///
/// A hub is a fixed list from the server, so it is ordered here and not by a
/// query. Only sorts this file can honour are offered: a sort that fell back to
/// title would show one order under another name.
Object? _hubSortValue(MediaItem item, String key) {
  int? positive(int? value) => value != null && value > 0 ? value : null;
  return switch (key) {
    // The reading the catalogue sorts on, so a hub and a wall agree.
    'titleSort' || 'title' => switch (normalizeTitleForMatching(item.titleSort ?? item.title)) {
      '' => null,
      final title => title,
    },
    'addedAt' => positive(item.addedAt),
    // The full date where the server sent one; the year alone would tie two
    // films of the same year and leave their order to chance.
    'originallyAvailableAt' =>
      DateTime.tryParse(item.originallyAvailableAt ?? '') ??
          (positive(item.year) == null ? null : DateTime(item.year!)),
    'year' || 'productionYear' => positive(item.year),
    'rating' => item.rating,
    'duration' || 'runtime' => positive(item.durationMs),
    'lastViewedAt' => positive(item.lastViewedAt),
    'viewCount' => positive(item.viewCount),
    _ => null,
  };
}

const Set<String> _hubSortKeys = {
  'titleSort',
  'title',
  'addedAt',
  'originallyAvailableAt',
  'year',
  'productionYear',
  'rating',
  'duration',
  'runtime',
  'lastViewedAt',
  'viewCount',
};

/// The sorts out of [offered] that a hub can carry out.
List<MediaSort> hubSupportedSorts(List<MediaSort> offered) => [
  for (final sort in offered)
    if (_hubSortKeys.contains(sort.key)) sort,
];

/// [items] ordered by [sortKey]. Items without a value come last in either
/// direction; equal values keep the order the server gave them.
List<MediaItem> sortHubItems(List<MediaItem> items, String sortKey, {required bool descending}) {
  final indexed = [for (var i = 0; i < items.length; i++) (i, items[i], _hubSortValue(items[i], sortKey))];
  indexed.sort((a, b) {
    final (ai, _, av) = a;
    final (bi, _, bv) = b;
    if (av == null || bv == null) {
      if (av == null && bv == null) return ai.compareTo(bi);
      return av == null ? 1 : -1;
    }
    final order = (av as Comparable<Object>).compareTo(bv);
    if (order == 0) return ai.compareTo(bi);
    return descending ? -order : order;
  });
  return [for (final (_, item, _) in indexed) item];
}
