/// What a profile may do with the sources of a title (hoofdstuk 15 of
/// docs/tvos-unified-experience.md).
library;

import '../../media/ids.dart';
import '../../media/media_item.dart';
import '../../media/media_server_client.dart';
import '../../media/unified/unified_media_source.dart';
import '../../utils/global_key_utils.dart';

/// What this profile may do with a server, read live at every decision: a
/// route outlives the moment its group was built.
class UnifiedSourceGate {
  const UnifiedSourceGate({
    required this.clientFor,
    required this.isOnline,
    required this.isAuthRejected,
    required this.isVisible,
    required this.isOwn,
    required this.hiddenLibraryKeys,
    required this.isRestrictedProfile,
    this.fresh,
  });

  final MediaServerClient? Function(ServerId serverId) clientFor;
  final bool Function(ServerId serverId) isOnline;
  final bool Function(ServerId serverId) isAuthRejected;
  final bool Function(ServerId serverId) isVisible;

  /// A server this viewer runs themselves. Viewing data stays off a server
  /// someone else runs: a mirrored play shows up on their dashboard.
  final bool Function(ServerId serverId) isOwn;
  final Set<String> Function() hiddenLibraryKeys;

  /// A children's profile. It keeps to the source it chose and the one the page
  /// shows: a third server may hold what those two hide from this profile.
  final Future<bool> Function() isRestrictedProfile;

  /// The session's newest watch state of an item, when it has one.
  final MediaItem Function(MediaItem item)? fresh;

  MediaItem freshen(MediaItem item) => fresh?.call(item) ?? item;

  bool _inView(UnifiedMediaSource source) {
    if (!isVisible(source.serverId)) return false;
    final libraryId = source.libraryId;
    return libraryId == null || !hiddenLibraryKeys().contains(buildGlobalKey(source.serverId, libraryId));
  }

  /// Whether [source] may be asked something right now.
  bool mayRead(UnifiedMediaSource source) =>
      _inView(source) &&
      !isAuthRejected(source.serverId) &&
      isOnline(source.serverId) &&
      clientFor(source.serverId) != null;

  /// Whether a write may be addressed to [source]. A server that is merely
  /// offline stays in: the queue holds the write. A rejected token does not: a
  /// reconnect does not fix it, and a queued row would replay under whoever
  /// signs in next. Only the viewer's own servers: playing from someone else's
  /// is fine, telling it about a play elsewhere is not.
  bool mayWrite(UnifiedMediaSource source) =>
      _inView(source) && !isAuthRejected(source.serverId) && isOwn(source.serverId);
}
