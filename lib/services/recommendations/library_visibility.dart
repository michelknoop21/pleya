import 'package:flutter/foundation.dart' show setEquals;

import '../../media/ids.dart';
import '../../media/media_item.dart';
import '../../media/media_kind.dart';
import '../../media/media_library.dart';
import '../../utils/global_key_utils.dart';
import '../unified_catalog/source_cursor.dart' show isCatalogLibraryVisible;

/// One server's library list, and the hidden keys it was fetched under: a list
/// from before the last change cannot vouch for a key it does not name.
typedef LibraryListing = ({List<MediaLibrary> libraries, Set<String> hiddenKeys});

/// The part of the profile's [hiddenKeys] that is about [serverId].
Set<String> hiddenKeysOf(String serverId, Set<String> hiddenKeys) => {
  for (final key in hiddenKeys)
    if (key.startsWith(buildGlobalKey(ServerId(serverId), ''))) key,
};

/// [isCatalogLibraryVisible] for a [library] listed by [serverId].
bool isLibraryVisibleOn(String serverId, MediaLibrary library, Set<String> hiddenKeys) => isCatalogLibraryVisible(
  library,
  hiddenForProfile: hiddenKeys.contains(buildGlobalKey(ServerId(serverId), library.id)),
);

/// Whether a recommendation row may show [MediaItem]s to this profile.
///
/// Fails closed, unlike `filterHiddenLibraryItems`: not every backend says
/// which library an unscoped list's item is in. Jellyfin and Emby report the
/// parent folder, Pleya Server nothing. On a server where the profile hides a
/// library that can hold films or series, such an item stays out of the rows;
/// a server without one is not affected.
class ProfileLibraryFilter {
  ProfileLibraryFilter({required this.hiddenKeys, required this.listings});

  final Set<String> hiddenKeys;
  final Map<String, LibraryListing> listings;
  final Map<String, bool Function(String? libraryId)> _byServer = {};

  bool admits(MediaItem item) {
    if (hiddenKeys.isEmpty) return true;
    final serverId = item.serverId;
    if (serverId == null) return false;
    return _byServer.putIfAbsent(serverId, () => _serverTest(serverId))(item.libraryId);
  }

  bool Function(String? libraryId) _serverTest(String serverId) {
    final own = hiddenKeysOf(serverId, hiddenKeys);
    if (own.isEmpty) return (_) => true;
    final listing = listings[serverId];
    final libraries = listing?.libraries ?? const <MediaLibrary>[];
    final visible = {for (final l in libraries) l.id: isLibraryVisibleOn(serverId, l, own)};
    // A key the list does not name is a library that is gone, but only when
    // the list is newer than the key.
    final listIsCurrent = listing != null && setEquals(listing.hiddenKeys, own);
    final hidesTitles =
        libraries.any((l) => !visible[l.id]! && !l.kind.isMusic && l.kind != MediaKind.photo) ||
        (!listIsCurrent && own.any((key) => !visible.containsKey(parseGlobalKey(key)?.ratingKey)));
    return (libraryId) {
      if (libraryId != null && own.contains(buildGlobalKey(ServerId(serverId), libraryId))) return false;
      return visible[libraryId] ?? !hidesTitles;
    };
  }
}
