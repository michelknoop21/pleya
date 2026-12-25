import 'package:flutter/foundation.dart' show setEquals;

import '../../media/ids.dart';
import '../../media/media_hub.dart';
import '../../media/media_item.dart';
import '../../media/media_kind.dart';
import '../../media/media_library.dart';
import '../../media/media_server_client.dart';
import '../../utils/app_logger.dart';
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

/// The library lists behind a [ProfileLibraryFilter], fetched only where the
/// profile hides something.
class ProfileLibraryListings {
  final Map<String, LibraryListing> _byServer = {};

  /// An empty answer is not kept: an offline server gives one too, and it
  /// would vouch for every hidden library being gone.
  Future<List<MediaLibrary>> fetch(MediaServerClient client, Set<String> hidden) async {
    final libraries = await client.fetchLibraries();
    if (libraries.isNotEmpty) _byServer[client.serverId.toString()] = (libraries: libraries, hiddenKeys: hidden);
    return libraries;
  }

  /// The filter for titles of [clients]. Lists a server's libraries only when
  /// the profile hides one there and the list at hand is older than that
  /// choice. [hiddenKeys] is asked again afterwards: a library may be hidden
  /// while the lists load.
  Future<ProfileLibraryFilter> filter(
    Iterable<MediaServerClient> clients,
    Future<Set<String>> Function() hiddenKeys,
  ) async {
    final hidden = await hiddenKeys();
    await Future.wait([
      for (final client in clients)
        if (hiddenKeysOf(client.serverId.toString(), hidden) case final own
            when own.isNotEmpty && !setEquals(_byServer[client.serverId.toString()]?.hiddenKeys, own))
          fetch(client, own).then<void>(
            (_) {},
            onError: (Object e, StackTrace s) {
              appLogger.w(
                'ProfileLibraryListings: fetchLibraries failed for ${client.serverId}',
                error: e,
                stackTrace: s,
              );
            },
          ),
    ]);
    return current(await hiddenKeys());
  }

  /// The filter over the lists at hand, without fetching any.
  ProfileLibraryFilter current(Set<String> hiddenKeys) =>
      ProfileLibraryFilter(hiddenKeys: hiddenKeys, listings: _byServer);

  void invalidate([ServerId? serverId]) => serverId == null ? _byServer.clear() : _byServer.remove(serverId.toString());
}

/// Whether a recommendation row may show [MediaItem]s to this profile.
///
/// Fails closed, unlike `filterHiddenLibraryItems`: not every backend says
/// which library an unscoped list's item is in. Jellyfin and Emby report the
/// parent folder, Pleya Server nothing. On a server where the profile hides a
/// library that can hold films or series, such an item stays out of the rows.
/// Music, photos, home and music videos, Live TV and books cannot; hiding one
/// of those only keeps out what is itself no film or series, because Live TV
/// programmes can turn up among the related titles.
class ProfileLibraryFilter {
  ProfileLibraryFilter({required this.hiddenKeys, required this.listings});

  final Set<String> hiddenKeys;
  final Map<String, LibraryListing> listings;
  final Map<String, bool Function(MediaItem item)> _byServer = {};

  bool admits(MediaItem item) {
    if (hiddenKeys.isEmpty) return true;
    final serverId = item.serverId;
    if (serverId == null) return false;
    return _byServer.putIfAbsent(serverId, () => _serverTest(serverId))(item);
  }

  /// [hubs] with only the admitted titles; a hub left without any is dropped.
  List<MediaHub> admittedHubs(List<MediaHub> hubs) => [
    for (final hub in hubs)
      if (hub.items.where(admits).toList() case final items)
        if (items.length == hub.items.length)
          hub
        else if (items.isNotEmpty)
          hub.copyWith(items: items, size: items.length),
  ];

  static bool _canHoldTitles(MediaLibrary library) =>
      !library.neverHoldsTitles &&
      !library.kind.isMusic &&
      library.kind != MediaKind.photo &&
      library.kind != MediaKind.clip;

  bool Function(MediaItem item) _serverTest(String serverId) {
    final own = hiddenKeysOf(serverId, hiddenKeys);
    if (own.isEmpty) return (_) => true;
    final listing = listings[serverId];
    final libraries = listing?.libraries ?? const <MediaLibrary>[];
    final visible = {for (final l in libraries) l.id: isLibraryVisibleOn(serverId, l, own)};
    // A key the list does not name is a library that is gone, but only when
    // the list is newer than the key.
    final listIsCurrent = listing != null && setEquals(listing.hiddenKeys, own);
    final hidesTitles =
        libraries.any((l) => !visible[l.id]! && _canHoldTitles(l)) ||
        (!listIsCurrent && own.any((key) => !visible.containsKey(parseGlobalKey(key)?.ratingKey)));
    return (item) {
      final libraryId = item.libraryId;
      if (libraryId != null && own.contains(buildGlobalKey(ServerId(serverId), libraryId))) return false;
      return visible[libraryId] ?? (!hidesTitles && (item.kind == MediaKind.movie || item.kind.isShowRelated));
    };
  }
}
