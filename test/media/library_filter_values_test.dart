import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/media/library_filter_values.dart';
import 'package:pleya/services/library_query_translator.dart';

void main() {
  const sep = libraryFilterValueSeparator;

  test('ticking adds a value, ticking again takes it out, the last one leaves nothing', () {
    final one = toggleLibraryFilterValue(null, '18');
    expect(one, '18');
    final two = toggleLibraryFilterValue(one, '28');
    expect(libraryFilterValues(two), ['18', '28']);
    expect(toggleLibraryFilterValue(two, '18'), '28');
    expect(toggleLibraryFilterValue('28', '28'), isNull);
  });

  test('a single stored value from before reads as one value', () {
    expect(libraryFilterValues('18'), ['18']);
    expect(libraryFilterValues(null), isEmpty);
  });

  test('the query carries each chosen value, and keeps a comma inside a name', () {
    final query = libraryQueryFromPlexMap(map: {'genre': 'Action, Adventure${sep}Drama', 'year': '1999${sep}2001'});
    expect(query.genres, ['Action, Adventure', 'Drama']);
    expect(query.years, [1999, 2001]);
  });

  test('Plex gets its comma, Jellyfin its bar', () {
    final query = libraryQueryFromPlexMap(map: {'genre': '18${sep}28'});
    expect(const PlexLibraryQueryTranslator().toQueryParameters(query)['genre'], '18,28');
    expect(const JellyfinLibraryQueryTranslator(userId: 'u', fields: 'x').toQueryParameters(query)['Genres'], '18|28');
    expect(libraryFiltersForPlexWire({'genre': '18${sep}28', 'unwatched': '1'}), {'genre': '18,28', 'unwatched': '1'});
  });
}
