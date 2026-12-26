import 'package:flutter/foundation.dart' show setEquals;

import '../../media/ids.dart';
import '../../media/library_query.dart';
import '../../media/media_backend.dart';
import '../../media/media_hub.dart';
import '../../media/media_item.dart';
import '../../media/media_kind.dart';
import '../../media/media_library.dart';
import '../../media/media_server_client.dart';
import '../../utils/app_logger.dart';
import '../../utils/global_key_utils.dart';
import '../../utils/media_server_http_client.dart';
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
  ProfileLibraryListings({this._list = _listLibraries});

  final Future<List<MediaLibrary>> Function(MediaServerClient client) _list;
  final Map<String, LibraryListing> _byServer = {};

  static Future<List<MediaLibrary>> _listLibraries(MediaServerClient client) => client.fetchLibraries();

  /// An empty answer is not kept: an offline server gives one too, and it
  /// would vouch for every hidden library being gone.
  Future<List<MediaLibrary>> fetch(MediaServerClient client, Set<String> hidden) async {
    final libraries = await _list(client);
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

  /// Whether [item] says itself that it is in a library this profile hides.
  bool isInHiddenLibrary(MediaItem item) =>
      item.serverId != null &&
      item.libraryId != null &&
      hiddenKeys.contains(buildGlobalKey(ServerId(item.serverId!), item.libraryId!));

  /// The libraries of [serverId] this profile sees. Throws when they are not
  /// known.
  List<MediaLibrary> visibleLibraries(String serverId) {
    final own = hiddenKeysOf(serverId, hiddenKeys);
    final libraries = listings[serverId]?.libraries ?? const <MediaLibrary>[];
    if (libraries.isEmpty) throw StateError('The libraries of $serverId are unknown');
    return [
      for (final library in libraries)
        if (isLibraryVisibleOn(serverId, library, own)) library,
    ];
  }

  /// Whether a title of [kind] can be in [library]. What is no film or series,
  /// a home video say, can be anywhere but in a library of one kind.
  bool canHold(MediaLibrary library, MediaKind kind) {
    final wanted = _titleKind(kind);
    if (wanted == null) {
      return !library.neverHoldsTitles && !library.kind.isMusic && !_ofOneKind.contains(library.kind);
    }
    return canHoldTitles(library) && (library.kind == wanted || !_ofOneKind.contains(library.kind));
  }

  static MediaKind? _titleKind(MediaKind kind) => kind == MediaKind.movie
      ? MediaKind.movie
      : kind.isShowRelated
      ? MediaKind.show
      : null;

  /// Whether films or series can be in [library] at all.
  static bool canHoldTitles(MediaLibrary library) =>
      !library.neverHoldsTitles &&
      !library.kind.isMusic &&
      library.kind != MediaKind.photo &&
      library.kind != MediaKind.clip;

  /// The libraries of [serverId] to ask one by one for titles of [kind] (any
  /// kind when null), or null when nothing hidden there can hold titles and one
  /// list of the whole server is enough.
  ///
  /// Throws when the server's libraries are not known: an empty answer would
  /// read as "there is nothing".
  List<MediaLibrary>? librariesToAsk(String serverId, {MediaKind? kind}) {
    final own = hiddenKeysOf(serverId, hiddenKeys);
    if (own.isEmpty) return null;
    final libraries = listings[serverId]?.libraries ?? const <MediaLibrary>[];
    if (libraries.isEmpty) throw StateError('The libraries of $serverId are unknown');
    if (kind == null ? !_hidesTitles(serverId, own) : !_hidesKind(serverId, own, kind)) return null;
    return [
      for (final library in libraries)
        if (isLibraryVisibleOn(serverId, library, own) &&
            (kind == null ? canHoldTitles(library) : canHold(library, kind)))
          library,
    ];
  }

  /// Libraries that hold nothing else. A mixed one comes under several names,
  /// depending on the server.
  static const _ofOneKind = {MediaKind.movie, MediaKind.show, MediaKind.collection, MediaKind.playlist};

  bool _hidesTitles(String serverId, Set<String> own) => _hides(serverId, own, canHoldTitles);

  /// Whether a title of [kind] can be in something hidden. Pleya Server's
  /// libraries hold films or series and nothing else, by contract, so there a
  /// hidden library of the other kind says nothing about it.
  bool _hidesKind(String serverId, Set<String> own, MediaKind kind) => _hides(
    serverId,
    own,
    (library) => library.backend == MediaBackend.pleyaServer ? canHold(library, kind) : canHoldTitles(library),
  );

  bool _hides(String serverId, Set<String> own, bool Function(MediaLibrary library) matters) {
    final listing = listings[serverId];
    final libraries = listing?.libraries ?? const <MediaLibrary>[];
    // A key the list does not name is a library that is gone, but only when
    // the list is newer than the key.
    final listIsCurrent = listing != null && setEquals(listing.hiddenKeys, own);
    return libraries.any((l) => !isLibraryVisibleOn(serverId, l, own) && matters(l)) ||
        (!listIsCurrent && own.any((key) => !libraries.any((l) => l.id == parseGlobalKey(key)?.ratingKey)));
  }

  bool Function(MediaItem item) _serverTest(String serverId) {
    final own = hiddenKeysOf(serverId, hiddenKeys);
    if (own.isEmpty) return (_) => true;
    final visible = {
      for (final l in listings[serverId]?.libraries ?? const <MediaLibrary>[])
        l.id: isLibraryVisibleOn(serverId, l, own),
    };
    final hides = {
      for (final kind in const [MediaKind.movie, MediaKind.show]) kind: _hidesKind(serverId, own, kind),
    };
    return (item) {
      final libraryId = item.libraryId;
      if (libraryId != null && own.contains(buildGlobalKey(ServerId(serverId), libraryId))) return false;
      return visible[libraryId] ?? !(hides[_titleKind(item.kind)] ?? true);
    };
  }
}

/// How many of one server's libraries are asked at the same time.
const int kLibraryRequestsAtOnce = 3;

/// The most libraries of one server asked about one list. What is only in a
/// further one stays out, like anything else that could not be placed.
const int kMostLibrariesAsked = 24;

/// [ask] for each of [libraries], [kLibraryRequestsAtOnce] at a time, answers
/// in the order of the list. One slow library holds up only its own place.
Future<List<T>> askPerLibrary<T>(List<MediaLibrary> libraries, Future<T> Function(MediaLibrary library) ask) async {
  final answers = <int, T>{};
  var next = 0;
  Future<void> worker() async {
    while (next < libraries.length) {
      final i = next++;
      answers[i] = await ask(libraries[i]);
    }
  }

  await Future.wait([for (var i = 0; i < kLibraryRequestsAtOnce; i++) worker()], eagerError: true);
  return [for (var i = 0; i < libraries.length; i++) answers[i] as T];
}

/// Every title of [personId] that [filter] admits, in the server's own order.
///
/// Read to the end instead of page by page, so what is left out makes no gaps.
/// [placed] finds the titles of a [LibraryLookupClient]; without it, those that
/// could be in a hidden library stay out.
Future<List<MediaItem>> fetchAdmittedPersonMedia(
  MediaServerClient client,
  String personId,
  ProfileLibraryFilter filter, {
  AbortController? abort,
  Future<List<MediaItem>> Function(List<MediaItem> items)? placed,
}) async {
  Future<List<MediaItem>> all(Future<LibraryPage<MediaItem>> Function(int start) fetchPage) async {
    final items = <MediaItem>[];
    LibraryPage<MediaItem> page;
    do {
      page = await fetchPage(items.length);
      items.addAll(page.items);
    } while (page.items.isNotEmpty && items.length < page.totalCount);
    return items;
  }

  const size = 200;
  final libraries = filter.librariesToAsk(client.serverId.toString());
  final items = await all((start) => client.fetchPersonMediaPage(personId, start: start, size: size, abort: abort));
  if (client is LibraryLookupClient && placed != null) return placed(items);
  if (libraries == null || client is! LibraryScopedClient) return items.where(filter.admits).toList();
  if (libraries.length > kMostLibrariesAsked) {
    appLogger.w('Person media: asking $kMostLibrariesAsked of ${libraries.length} libraries on ${client.serverId}');
  }
  final inLibraries = {
    for (final titles in await askPerLibrary(
      libraries.take(kMostLibrariesAsked).toList(),
      (library) => all(
        (start) => client.fetchPersonMediaPageInLibrary(library.id, personId, start: start, size: size, abort: abort),
      ),
    ))
      for (final item in titles) item.id: item,
  };
  return [for (final item in items) inLibraries[item.id] ?? item].where(filter.admits).toList();
}
