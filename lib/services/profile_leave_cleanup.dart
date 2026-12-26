import 'dart:async';

import '../profiles/active_profile_provider.dart';
import '../utils/app_logger.dart';
import 'api_cache.dart';
import 'system_shelf_service.dart';

/// Removes what the previous profile leaves outside its own session, as soon as
/// another profile is active or none is:
///
/// - the launcher shelf. It lives outside the app and is only rewritten after a
///   successful Home load, which may never come for a profile without a server.
/// - the volatile API cache. A Plex answer is kept per server and not per user,
///   so the next profile would get this one's watch state when its own request
///   fails. Pinned rows belong to downloads and stay.
///
/// Sits above the profile session on purpose: everything in there is torn down
/// by the switch itself.
class ProfileLeaveCleanup {
  ProfileLeaveCleanup(this._profiles) {
    _profiles.addListener(_check);
    _check();
  }

  final ActiveProfileProvider _profiles;
  bool _started = false;
  String? _lastActiveId;

  void _check() {
    // Before that nobody is active yet, which says nothing.
    if (!_profiles.isInitialized) return;
    final activeId = _profiles.activeId;
    if (!_started) {
      _started = true;
      _lastActiveId = _profiles.launchProfileId;
      if (activeId != null && activeId == _lastActiveId) return;
    } else if (activeId == _lastActiveId) {
      return;
    }
    _lastActiveId = activeId;
    unawaited(SystemShelfService().clear());
    unawaited(_clearCache());
  }

  static Future<void> _clearCache() async {
    try {
      await ApiCache.instance.clearVolatile();
    } catch (e, st) {
      appLogger.w('Failed to clear the API cache for the next profile', error: e, stackTrace: st);
    }
  }

  void dispose() => _profiles.removeListener(_check);
}
