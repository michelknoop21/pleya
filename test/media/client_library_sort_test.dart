import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/media/client_library_sort.dart';
import 'package:pleya/media/library_query.dart';
import 'package:pleya/media/media_item.dart';
import 'package:pleya/media/media_kind.dart';

MediaItem _film(String title, {String? sortTitle, int? year}) =>
    PlexMediaItem(id: title, kind: MediaKind.movie, title: title, titleSort: sortTitle, year: year, serverId: 'local');

void main() {
  final items = [_film('Zulu', year: 1964), _film('alien', year: 1979), _film('The Matrix', sortTitle: 'Matrix')];
  List<String?> titles(LibrarySort? sort) => [for (final item in sortLibraryOnClient(items, sort)) item.title];

  test('title ignores case and follows the sort title, as the catalogue merge does', () {
    expect(titles(const LibrarySort(field: 'title', direction: LibrarySortDirection.ascending)), [
      'alien',
      'The Matrix',
      'Zulu',
    ]);
    expect(titles(const LibrarySort(field: 'titleSort', direction: LibrarySortDirection.descending)), [
      'Zulu',
      'The Matrix',
      'alien',
    ]);
  });

  test('the other fields and no sort are unchanged', () {
    expect(titles(const LibrarySort(field: 'year', direction: LibrarySortDirection.ascending)), [
      'The Matrix',
      'Zulu',
      'alien',
    ]);
    expect(titles(null), ['Zulu', 'alien', 'The Matrix']);
  });
}
