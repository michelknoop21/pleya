import '../media/ids.dart';
import '../media/media_backend.dart';
import '../media/media_hub.dart';
import '../media/media_item.dart';
import '../media/media_kind.dart';
import '../media/media_library.dart';
import '../utils/app_logger.dart';
import 'api_cache.dart';
import 'recommendations/library_visibility.dart';

/// Persists the last successfully loaded Discover payload (Continue Watching,
/// hubs, latest movies) so a cold start can render the previous session's home
/// screen instantly while the network refresh runs in the background.
///
/// One pinned row per profile in the existing [ApiCache] Drift table under a
/// synthetic server id, so it survives [ApiCache.clearVolatile]. Read and
/// written through that profile's [DiscoverSnapshotStore].
class DiscoverSnapshot {
  final List<MediaItem> onDeck;
  final List<MediaHub> hubs;
  final List<MediaItem> latestMovies;

  /// The libraries as they were listed at the time, so the choice of libraries
  /// can be applied before any server has answered.
  final List<MediaLibrary> libraries;

  const DiscoverSnapshot({
    required this.onDeck,
    required this.hubs,
    required this.latestMovies,
    this.libraries = const [],
  });

  /// The filter for a profile that hides [hiddenKeys], from [libraries] alone.
  ProfileLibraryFilter filterFor(Set<String> hiddenKeys) {
    final byServer = <String, List<MediaLibrary>>{};
    for (final library in libraries) {
      if (library.serverId case final serverId?) (byServer[serverId] ??= []).add(library);
    }
    return ProfileLibraryFilter(
      hiddenKeys: hiddenKeys,
      // No hidden keys on the lists: they may be older than any choice.
      listings: {for (final entry in byServer.entries) entry.key: (libraries: entry.value, hiddenKeys: const {})},
    );
  }

  /// What a profile that hides [hiddenKeys] may see of this.
  DiscoverSnapshot visibleTo(Set<String> hiddenKeys) {
    final filter = filterFor(hiddenKeys);
    return DiscoverSnapshot(
      onDeck: onDeck.where(filter.admits).toList(),
      hubs: filter.admittedHubs(hubs),
      latestMovies: latestMovies.where(filter.admits).toList(),
      libraries: libraries,
    );
  }

  factory DiscoverSnapshot._fromJson(Map<String, dynamic> json) => DiscoverSnapshot(
    onDeck: _items(json['onDeck']),
    hubs: [for (final hub in (json['hubs'] as List? ?? const [])) _hubFromJson(hub as Map<String, dynamic>)],
    latestMovies: _items(json['latestMovies']),
    libraries: [
      for (final library in (json['libraries'] as List? ?? const [])) _libraryFromJson(library as Map<String, dynamic>),
    ],
  );

  Map<String, dynamic> _toJson() => {
    'onDeck': [for (final item in onDeck) item.toJson()],
    'hubs': [for (final hub in hubs) _hubToJson(hub)],
    'latestMovies': [for (final item in latestMovies) item.toJson()],
    'libraries': [for (final library in libraries) _libraryToJson(library)],
  };

  static Map<String, dynamic> _libraryToJson(MediaLibrary library) => {
    'id': library.id,
    'backend': library.backend.id,
    'kind': library.kind.id,
    'hidden': library.hidden,
    'neverHoldsTitles': library.neverHoldsTitles,
    'serverId': library.serverId,
  };

  static MediaLibrary _libraryFromJson(Map<String, dynamic> json) => MediaLibrary(
    id: json['id'] as String,
    backend: MediaBackend.fromId(json['backend'] as String),
    title: '',
    kind: MediaKind.fromString(json['kind'] as String?),
    hidden: json['hidden'] as bool? ?? false,
    neverHoldsTitles: json['neverHoldsTitles'] as bool? ?? false,
    serverId: json['serverId'] as String?,
  );

  static List<MediaItem> _items(Object? list) => [
    for (final item in (list as List? ?? const [])) MediaItem.fromJson(item as Map<String, dynamic>),
  ];

  static Map<String, dynamic> _hubToJson(MediaHub hub) => {
    'id': hub.id,
    'identifier': hub.identifier,
    'title': hub.title,
    'type': hub.type,
    'size': hub.size,
    'more': hub.more,
    'libraryId': hub.libraryId,
    'serverId': hub.serverId,
    'serverName': hub.serverName,
    'items': [for (final item in hub.items) item.toJson()],
  };

  static MediaHub _hubFromJson(Map<String, dynamic> json) => MediaHub(
    id: json['id'] as String,
    identifier: json['identifier'] as String?,
    title: json['title'] as String,
    type: json['type'] as String,
    size: json['size'] as int? ?? 0,
    more: json['more'] as bool? ?? false,
    libraryId: json['libraryId'] as String?,
    serverId: json['serverId'] as String?,
    serverName: json['serverName'] as String?,
    items: _items(json['items']),
  );
}

/// The snapshot of one profile, for the length of one profile session.
///
/// Opened anew per session: a session that outlives its profile (deleted, or
/// signed out while a load was still running) can no longer write.
class DiscoverSnapshotStore {
  DiscoverSnapshotStore(this.profileId) : _epoch = _epochOf(profileId);

  final String profileId;
  final int _epoch;

  static final ServerId _serverId = ServerId('discover-snapshot');

  /// The row from before snapshots were per profile. It names no owner, so it
  /// is thrown away and never read.
  static const String _unownedEndpoint = 'home';

  static String _endpointOf(String profileId) => 'home/$profileId';

  static int _allEpoch = 0;
  static final Map<String, int> _profileEpochs = {};
  static int _epochOf(String profileId) => _allEpoch + (_profileEpochs[profileId] ?? 0);

  bool get _isCurrent => _epoch == _epochOf(profileId);

  Future<DiscoverSnapshot?> load() async {
    try {
      await ApiCache.instance.delete(_serverId, _unownedEndpoint);
      final json = await ApiCache.instance.get(_serverId, _endpointOf(profileId));
      return json == null || !_isCurrent ? null : DiscoverSnapshot._fromJson(json);
    } catch (_) {
      return null; // Corrupt/stale snapshot: fall back to the normal load path.
    }
  }

  /// [isCurrentProfile] is asked once more right before the write.
  Future<void> save(DiscoverSnapshot snapshot, {bool Function()? isCurrentProfile}) async {
    final cache = ApiCache.instance;
    final endpoint = _endpointOf(profileId);
    await cache.putIfCurrent(
      _serverId,
      endpoint,
      snapshot._toJson(),
      () => _isCurrent && (isCurrentProfile?.call() ?? true),
    );
    await cache.pin(_serverId, endpoint);
  }

  /// The profile is being deleted.
  static Future<void> deleteForProfile(String profileId) async {
    _profileEpochs.update(profileId, (n) => n + 1, ifAbsent: () => 1);
    await _wipe((cache) => cache.delete(_serverId, _endpointOf(profileId)));
  }

  /// Signing out of everything.
  static Future<void> deleteAll() async {
    _allEpoch++;
    await _wipe((cache) => cache.deleteForServer(_serverId));
  }

  static Future<void> _wipe(Future<void> Function(ApiCache cache) delete) async {
    try {
      await delete(ApiCache.instance);
    } catch (e, st) {
      appLogger.w('Discover snapshot could not be removed', error: e, stackTrace: st);
    }
  }
}
