import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/services/unified_catalog/catalog_visit.dart';
import 'package:pleya/services/unified_catalog/unified_catalog_filters.dart';

void main() {
  const library = UnifiedCatalogFilterSelection(libraryKeys: {'s1:A'});
  const libraryAndGenre = UnifiedCatalogFilterSelection(libraryKeys: {'s1:A'}, genres: {'Drama'});
  const genre = UnifiedCatalogFilterSelection(genres: {'Drama'});

  group('the plain catalogue', () {
    const visit = CatalogVisit(null);
    test('stores what the viewer chooses, and clears to everything', () {
      expect(visit.persists, isTrue);
      const cleared = UnifiedCatalogPreferences();
      expect(visit.resolve(cleared), cleared);
      expect(visit.canClear(genre), isTrue);
      expect(visit.canClear(UnifiedCatalogFilterSelection.empty), isFalse);
    });
  });

  group('a visit to one library', () {
    const visit = CatalogVisit(UnifiedCatalogPreferences(filters: library));
    test('stores nothing', () => expect(visit.persists, isFalse));

    test('clearing returns to the library, not to every library', () {
      expect(visit.resolve(const UnifiedCatalogPreferences()).filters, library);
    });

    test('a filter chosen inside it is applied as chosen', () {
      expect(visit.resolve(const UnifiedCatalogPreferences(filters: libraryAndGenre)).filters, libraryAndGenre);
    });

    test('there is something to clear only once the viewer added to it', () {
      expect(visit.canClear(library), isFalse);
      expect(visit.canClear(libraryAndGenre), isTrue);
    });
  });
}
