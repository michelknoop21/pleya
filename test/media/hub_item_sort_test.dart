import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/media/hub_item_sort.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';
import 'package:pleya/media/media_sort.dart';

MediaItem _film(String title, {String? sortTitle, int? year, String? released, int? durationMs, int? lastViewedAt}) =>
    PlexMediaItem(
      id: title,
      kind: MediaKind.movie,
      title: title,
      titleSort: sortTitle,
      year: year,
      originallyAvailableAt: released,
      durationMs: durationMs,
      lastViewedAt: lastViewedAt,
      serverId: 'p',
    );

List<String?> _titles(List<MediaItem> items) => [for (final item in items) item.title];

void main() {
  test('only sorts the hub can carry out are offered', () {
    final offered = [
      MediaSort(key: 'titleSort', title: 'Title'),
      MediaSort(key: 'audienceRating', title: 'Audience'),
      MediaSort(key: 'duration', title: 'Duration'),
      MediaSort(key: 'mediaHeight', title: 'Resolution'),
    ];
    expect([for (final sort in hubSupportedSorts(offered)) sort.key], ['titleSort', 'duration']);
  });

  test('title follows the sort title and ignores case', () {
    final items = [_film('The Zebra', sortTitle: 'Zebra'), _film('alien'), _film('Brazil')];
    expect(_titles(sortHubItems(items, 'titleSort', descending: false)), ['alien', 'Brazil', 'The Zebra']);
  });

  test('release date orders within a year, which the year alone cannot', () {
    final items = [
      _film('December', year: 2021, released: '2021-12-01'),
      _film('March', year: 2021, released: '2021-03-01'),
      _film('Older', year: 2019),
    ];
    expect(_titles(sortHubItems(items, 'originallyAvailableAt', descending: false)), ['Older', 'March', 'December']);
  });

  test('duration and last played are real orders, not a fallback to title', () {
    final items = [
      _film('A', durationMs: 9000, lastViewedAt: 10),
      _film('B', durationMs: 3000, lastViewedAt: 30),
      _film('C', durationMs: 6000, lastViewedAt: 20),
    ];
    expect(_titles(sortHubItems(items, 'duration', descending: false)), ['B', 'C', 'A']);
    expect(_titles(sortHubItems(items, 'lastViewedAt', descending: true)), ['B', 'C', 'A']);
  });

  test('equal values keep the order the server gave', () {
    final items = [_film('B', year: 2000), _film('A', year: 2000), _film('C', year: 1999)];
    expect(_titles(sortHubItems(items, 'year', descending: true)), ['B', 'A', 'C']);
    expect(_titles(sortHubItems(items, 'productionYear', descending: false)), ['C', 'B', 'A']);
  });

  test('a title without a value comes last in either direction', () {
    final items = [_film('Unknown'), _film('Old', year: 1990), _film('New', year: 2020)];
    expect(_titles(sortHubItems(items, 'year', descending: false)), ['Old', 'New', 'Unknown']);
    expect(_titles(sortHubItems(items, 'year', descending: true)), ['New', 'Old', 'Unknown']);
  });
}
