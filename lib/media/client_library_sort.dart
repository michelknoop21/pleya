import '../utils/title_normalizer.dart';
import 'library_query.dart';
import 'media_item.dart';

/// Ordering a library on the client, for the backends that hold the whole
/// list in memory (a local folder, Pleya Share).
///
/// Title uses the reading the catalogue's merge compares on: the sort title
/// where there is one, case and punctuation aside. A stream ordered any other
/// way is merged out of order next to a server's.
List<MediaItem> sortLibraryOnClient(List<MediaItem> items, LibrarySort? sort) {
  final sorted = List<MediaItem>.of(items);
  if (sort == null) return sorted;
  final descending = sort.direction == LibrarySortDirection.descending;
  String title(MediaItem item) => normalizeTitleForMatching(item.titleSort ?? item.title);
  int compare(MediaItem a, MediaItem b) {
    final result = switch (sort.field) {
      'addedAt' => (a.addedAt ?? 0).compareTo(b.addedAt ?? 0),
      'year' => (a.year ?? 0).compareTo(b.year ?? 0),
      'lastViewedAt' => (a.lastViewedAt ?? 0).compareTo(b.lastViewedAt ?? 0),
      'rating' => (a.rating ?? 0).compareTo(b.rating ?? 0),
      'viewCount' => (a.viewCount ?? 0).compareTo(b.viewCount ?? 0),
      _ => title(a).compareTo(title(b)),
    };
    return descending ? -result : result;
  }

  sorted.sort(compare);
  return sorted;
}
