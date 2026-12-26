import '../../media/media_item.dart';
import '../../media/media_server_client.dart';
import '../data_aggregation_service.dart';
import '../recommendations/library_visibility.dart';
import '../recommendations/title_places.dart';

/// What the kijklijst may show of the libraries on the servers: a favourite, or
/// the copy found for a title, can be in one the active profile hides.
class WatchlistVisibility {
  const WatchlistVisibility({required this.hiddenKeys, required this._service});

  /// The profile's choice, read once it is loaded.
  final Future<Set<String>> Function() hiddenKeys;
  final DataAggregationService _service;

  Future<VisibleTitles> visible(MediaServerClient client, List<MediaItem> items, AskLibrary inLibrary) async =>
      _service.visibleTitlesOf(client, items, await hiddenKeys(), inLibrary);

  /// Takes over where the titles of a stored list were.
  void remember(Iterable<MediaItem> items) => _service.rememberPlaces(items);

  /// The filter over the library lists at hand, without asking a server.
  ProfileLibraryFilter atHand(Set<String> hiddenKeys) => _service.libraryFilterAtHand(hiddenKeys);
}
