/// Several values of one category in a library's filter choice.
///
/// The choice is a `Map<String, String>`, one string per category, and that
/// shape is what is stored and synced. Several values share the string, set
/// apart by a character no value holds. A comma would not do: Jellyfin genres
/// are names and a name may carry one ("Action, Adventure").
const String libraryFilterValueSeparator = '\u001f';

/// The values in [raw], in the order they were chosen.
List<String> libraryFilterValues(String? raw) => [
  for (final value in (raw ?? '').split(libraryFilterValueSeparator))
    if (value.isNotEmpty) value,
];

/// [raw] with [value] added, or taken out when it was in. Null when nothing is left.
String? toggleLibraryFilterValue(String? raw, String value) {
  final values = libraryFilterValues(raw);
  if (!values.remove(value)) values.add(value);
  return values.isEmpty ? null : values.join(libraryFilterValueSeparator);
}

/// [filters] as Plex reads them on the wire, where a comma sets values apart.
/// Plex values are ids, so a comma is safe there.
Map<String, String> libraryFiltersForPlexWire(Map<String, String> filters) => {
  for (final entry in filters.entries) entry.key: entry.value.replaceAll(libraryFilterValueSeparator, ','),
};
