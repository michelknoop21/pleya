import 'unified_catalog_filters.dart';

/// How one opening of the catalogue treats the viewer's choices.
///
/// Opened plain, the catalogue shows the stored filter and stores every change.
/// Opened on an [entry] (one library from the TV library page, "Alle" of a Home
/// row), it is a visit: what the viewer changes holds for that visit and the
/// stored filter stays as it was, and clearing returns to the filter the visit
/// began with instead of to everything. Owner decision F10, 22 December 2026:
/// before it, an edit inside one library became the stored filter for the whole
/// catalogue, library restriction included.
class CatalogVisit {
  const CatalogVisit(this.entry);

  /// The filter this opening began with, or null for the stored one.
  final UnifiedCatalogPreferences? entry;

  /// Whether changes are written to the store.
  bool get persists => entry == null;

  /// What "no filters" means here.
  UnifiedCatalogFilterSelection get baseFilters => entry?.filters ?? UnifiedCatalogFilterSelection.empty;

  /// [chosen] as this opening applies it: an emptied filter set is the base.
  ///
  /// A panel hands back a selection, not what the viewer pressed, so "Clear
  /// all" and unticking the last filter by hand are the same thing here. On a
  /// visit to one library, unticking only that library therefore changes
  /// nothing; unticking it together with another choice does lift it.
  UnifiedCatalogPreferences resolve(UnifiedCatalogPreferences chosen) =>
      chosen.filters.isEmpty && entry != null ? chosen.copyWith(filters: baseFilters) : chosen;

  /// Whether [current] holds anything that clearing would remove.
  bool canClear(UnifiedCatalogFilterSelection current) => current != baseFilters;
}
