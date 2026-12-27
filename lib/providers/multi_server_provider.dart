import 'dart:async';
import '../media/ids.dart';

import 'package:flutter/foundation.dart';

import '../media/media_server_client.dart';
import '../media/server_administration.dart';
import '../models/livetv_dvr.dart';
import '../mixins/disposable_change_notifier_mixin.dart';
import '../services/plex_client.dart';
import '../services/data_aggregation_service.dart';
import '../services/multi_server_manager.dart';
import '../connection/connection.dart';
import '../utils/app_logger.dart';

/// Cached info about a DVR-enabled server
class LiveTvServerInfo {
  final String serverId;
  final String dvrKey;
  final String? lineup;

  /// Full DVR objects including channel mappings (avoids re-fetching in LiveTvScreen)
  final List<LiveTvDvr> dvrs;

  LiveTvServerInfo({required this.serverId, required this.dvrKey, this.lineup, this.dvrs = const []});
}

/// Provider for multi-server Plex connections
/// Manages multiple PlexClient instances and provides data aggregation
class MultiServerProvider extends ChangeNotifier with DisposableChangeNotifierMixin {
  final MultiServerManager _serverManager;
  final DataAggregationService _aggregationService;
  StreamSubscription? _statusSubscription;

  /// Whether any connected server has Live TV / DVR
  bool _hasLiveTv = false;
  bool get hasLiveTv => _hasLiveTv;

  bool _lastLiveTvCheckWasConclusive = false;

  /// Whether the most recent [checkLiveTvAvailability] actually saw the whole
  /// profile.
  ///
  /// [hasLiveTv] is the result of a poll, and a poll cannot tell "this profile
  /// has no tuner" apart from "the server with the tuner did not answer just
  /// now": an offline server never enters the loop at all, and one that throws
  /// is caught and skipped. Both leave [hasLiveTv] false without anything
  /// having changed about the profile.
  ///
  /// This flag is true only when every expected server was online *and*
  /// answered, which is the one case where a negative result is a fact about
  /// the profile rather than about the network. Hoofdstuk 19 of
  /// docs/tvos-unified-experience.md needs exactly that distinction, so the TV
  /// navigation item does not disappear — shifting every destination beside it
  /// sideways — on a transient dip.
  bool get lastLiveTvCheckWasConclusive => _lastLiveTvCheckWasConclusive;

  /// Info about servers with DVR capability
  final List<LiveTvServerInfo> _liveTvServers = [];
  List<LiveTvServerInfo> get liveTvServers => List.unmodifiable(_liveTvServers);

  /// Previously-seen set of online server IDs, used to detect new servers
  Set<String> _previousOnlineServerIds = {};

  /// Invoked with the current visibility-filtered online server ids whenever
  /// the manager's status stream fires (a server connects, reconnects, drops,
  /// or its auth state changes). Lets data providers (`LibrariesProvider`,
  /// `DiscoverProvider`) reload when the online set grows — servers bind in
  /// waves and slow ones reconnect after the initial load — without coupling
  /// the providers by type. Each consumer registers in its constructor and
  /// removes itself in dispose (this provider outlives the profile-scoped
  /// consumers).
  final List<void Function(Set<String> onlineServerIds)> _onlineServersListeners = [];

  void addOnlineServersListener(void Function(Set<String> onlineServerIds) listener) {
    _onlineServersListeners.add(listener);
  }

  void removeOnlineServersListener(void Function(Set<String> onlineServerIds) listener) {
    _onlineServersListeners.remove(listener);
  }

  @visibleForTesting
  int get onlineServersListenerCount => _onlineServersListeners.length;

  /// Visibility filter applied by the active app profile. `null` means
  /// "all servers visible" (no profile restriction); otherwise only server
  /// ids in the set surface through [serverIds] / [onlineServerIds].
  /// State lives on [MultiServerManager] so the download client resolver
  /// applies the same filter; this provider owns mutation + notification.
  Set<String>? get _visibleServerIds => _serverManager.visibleServerIds;

  /// True once the active profile has explicitly resolved visibility. An empty
  /// set is meaningful: the profile has servers, but none are currently visible.
  bool get hasExplicitVisibleServerFilter => _visibleServerIds != null;

  /// Server ids the active profile is expected to have access to, including
  /// unreachable servers that do not have a live client in [MultiServerManager].
  /// This is intentionally separate from [_visibleServerIds]: visible ids drive
  /// UI/API surfaces, expected ids drive offline/auth decisions.
  Set<String> _cacheDeniedServerIds = {};
  Set<String> get cacheDeniedServerIds => Set.unmodifiable(_cacheDeniedServerIds);
  void setCacheDeniedServerIds(Set<String> ids) {
    _cacheDeniedServerIds = Set.of(ids);
    safeNotifyListeners();
  }

  Set<String>? _expectedVisibleServerIds;

  /// Which of the expected servers are a local folder or a share. Only the
  /// connection knows that of one that has no client yet. Set before
  /// [setExpectedVisibleServerIds], which notifies.
  Set<String> localSourceIds = const {};

  /// Replace the active visibility filter and notify listeners. Pass `null`
  /// to clear the filter (all servers visible). Idempotent — does nothing
  /// when [ids] equals the current filter.
  void setVisibleServerIds(Set<String>? ids) {
    if (_visibleServerIds == null && ids == null) return;
    if (_visibleServerIds != null &&
        ids != null &&
        _visibleServerIds!.length == ids.length &&
        _visibleServerIds!.containsAll(ids)) {
      return;
    }
    _serverManager.setVisibleServerIds(ids);
    _pruneLiveTvServersForVisibility();
    safeNotifyListeners();
    _refreshLiveTvAvailabilitySoon();
  }

  /// Replace the expected active-profile server ids. Pass `null` to fall back
  /// to the live visible ids when no profile-scoped expectation is known.
  void setExpectedVisibleServerIds(Set<String>? ids) {
    if (_expectedVisibleServerIds == null && ids == null) return;
    if (_expectedVisibleServerIds != null &&
        ids != null &&
        _expectedVisibleServerIds!.length == ids.length &&
        _expectedVisibleServerIds!.containsAll(ids)) {
      return;
    }
    _expectedVisibleServerIds = ids;
    safeNotifyListeners();
  }

  /// Add [serverId] to the active visibility filter. Used after adding a
  /// connection inline (without a profile switch), so the new server
  /// becomes visible without the binder having to re-run. Initializes the
  /// filter to a one-element set when no filter is currently set.
  void addToVisibleServerIds(ServerId serverId) {
    final current = _visibleServerIds;
    if (current == null) {
      _serverManager.setVisibleServerIds({serverId});
      _expectedVisibleServerIds = {...?_expectedVisibleServerIds, serverId};
      safeNotifyListeners();
      _refreshLiveTvAvailabilitySoon();
      return;
    }
    if (current.contains(serverId)) return;
    _serverManager.setVisibleServerIds({...current, serverId});
    _expectedVisibleServerIds = {...?_expectedVisibleServerIds, serverId};
    safeNotifyListeners();
    _refreshLiveTvAvailabilitySoon();
  }

  void _pruneLiveTvServersForVisibility() {
    final filter = _visibleServerIds;
    if (filter == null) return;
    _liveTvServers.removeWhere((s) => !filter.contains(s.serverId));
    _hasLiveTv = _liveTvServers.isNotEmpty;
  }

  void _refreshLiveTvAvailabilitySoon() {
    scheduleMicrotask(() {
      if (!isDisposed) unawaited(checkLiveTvAvailability());
    });
  }

  @visibleForTesting
  void debugSetLiveTvServersForTesting(List<LiveTvServerInfo> servers) {
    _liveTvServers
      ..clear()
      ..addAll(servers);
    _hasLiveTv = servers.isNotEmpty;
  }

  MultiServerProvider(this._serverManager, this._aggregationService) {
    // Listen to server status changes
    _statusSubscription = _serverManager.statusStream.listen((_) {
      _promoteOnlineExpectedServers();
      final currentOnline = Set<String>.from(onlineServerIds);
      final hasNewServer = currentOnline.any((id) => !_previousOnlineServerIds.contains(id));
      _previousOnlineServerIds = currentOnline;

      safeNotifyListeners();

      // Reload data providers when the online set changes. Each listener owns
      // the "is anything actually new to me?" decision (their loaded sets can
      // differ from _previousOnlineServerIds after a load error or a profile
      // switch that cleared them), so notify unconditionally and let them decide.
      for (final listener in List.of(_onlineServersListeners)) {
        listener(currentOnline);
      }

      // Only re-check live TV when a new server came online
      if (hasNewServer) {
        checkLiveTvAvailability();
      }
    });
  }

  void _promoteOnlineExpectedServers() {
    final visible = _visibleServerIds;
    final expected = _expectedVisibleServerIds;
    if (visible == null || expected == null || expected.isEmpty) return;

    final onlineExpected = _serverManager.onlineServerIds.where(expected.contains).where((id) => !visible.contains(id));
    if (onlineExpected.isEmpty) return;

    _serverManager.setVisibleServerIds({...visible, ...onlineExpected});
  }

  /// Get the multi-server manager
  MultiServerManager get serverManager => _serverManager;

  /// Get the data aggregation service
  DataAggregationService get aggregationService => _aggregationService;

  /// Get client for specific server.
  MediaServerClient? getClientForServer(ServerId serverId) {
    return _serverManager.getClient(serverId);
  }

  /// Get the [PlexClient] for a server, or `null` if the server is Jellyfin
  /// (or not registered). Use for Plex-only flows that don't yet have a
  /// backend-neutral equivalent.
  PlexClient? getPlexClientForServer(ServerId serverId) {
    return _serverManager.getPlexClient(serverId);
  }

  /// Get all online server IDs (visibility-filtered).
  List<String> get onlineServerIds {
    final all = _serverManager.onlineServerIds;
    final filter = _visibleServerIds;
    if (filter == null) return all;
    return all.where(filter.contains).toList();
  }

  /// Get all server IDs (visibility-filtered).
  List<String> get serverIds {
    final all = _serverManager.serverIds;
    final filter = _visibleServerIds;
    if (filter == null) return all;
    return all.where(filter.contains).toList();
  }

  /// Server ids the active profile is expected to have, including unreachable
  /// Plex servers that have no live client yet.
  List<String> get expectedServerIds {
    final expected = _expectedVisibleServerIds;
    if (expected != null) return expected.toList(growable: false);
    return serverIds;
  }

  /// Whether the active profile has no such server, rather than one that does
  /// not answer.
  bool isServerUnavailableToProfile(ServerId serverId) =>
      hasExplicitVisibleServerFilter && !expectedServerIds.contains(serverId);

  /// Check if a server is online (and visible under the active profile).
  bool isServerOnline(ServerId serverId) {
    final filter = _visibleServerIds;
    if (filter != null && !filter.contains(serverId)) return false;
    return _serverManager.isServerOnline(serverId);
  }

  /// Get number of online servers
  int get onlineServerCount => onlineServerIds.length;

  /// Get number of total servers
  int get totalServerCount => serverIds.length;

  /// Check if any servers are connected
  bool get hasConnectedServers => onlineServerCount > 0;

  /// Whether at least one online server is a Plex server. Used to gate
  /// Plex-only chrome (server-activities popover, conflict-resolution
  /// helpers) so they don't render against a Jellyfin-only profile.
  bool get hasOnlinePlexServers => onlineServerIds.any((id) => _serverManager.getPlexClient(ServerId(id)) != null);

  /// The jobs a non-Plex server shows in the server-tasks popover (Pleya
  /// Server jobs, Jellyfin tasks), or null when this profile may not read
  /// them. Plex keeps its own `/activities` read there.
  ServerJobsClient? serverTasksClient(ServerId serverId) {
    return switch (_serverManager.getClient(serverId)) {
      PlexClient() => null,
      final ServerJobsClient jobs
          when jobs.supportsServerAdministration && _serverManager.canAdministerServer(serverId) =>
        jobs,
      _ => null,
    };
  }

  /// Whether the server-tasks popover has a server to ask.
  bool get hasOnlineServerTasks => onlineServerIds.any(
    (id) => _serverManager.getPlexClient(ServerId(id)) != null || serverTasksClient(ServerId(id)) != null,
  );

  /// Visibility-filtered server ids whose latest health probe was rejected
  /// with HTTP 401/403 (token expired or revoked). UI uses this to show a
  /// "Sign in again" banner distinct from generic "Server offline".
  List<String> get authErrorServerIds {
    final all = _serverManager.authErrorServerIds;
    final filter = _expectedVisibleServerIds ?? _visibleServerIds;
    if (filter == null) return all.toList();
    return all.where(filter.contains).toList();
  }

  /// Whether [connection] is the row whose sign-in [authErrorServerIds] speaks
  /// of. Two accounts on one server share a server id; only the bound one was
  /// probed.
  bool isBoundPleyaConnection(PleyaServerConnection connection) => _serverManager.isBoundPleyaConnection(connection);

  /// Whether any visible server currently has an auth error.
  bool get hasAuthErrorServers => authErrorServerIds.isNotEmpty;

  /// Display names for the visible auth-errored servers, in stable order.
  /// Falls back to the server id when the client doesn't expose a name.
  List<({ServerId serverId, String displayName})> get authErrorServers {
    return authErrorServerIds
        .map((id) => (serverId: ServerId(id), displayName: _serverManager.serverDisplayName(ServerId(id))))
        .toList();
  }

  /// Clear all server connections
  void clearAllConnections() {
    // Signing out, not switching profiles: the sessions end with the rows.
    _serverManager.closePleyaServerSessions();
    _serverManager.disconnectAll();
    _serverManager.setVisibleServerIds(null);
    _expectedVisibleServerIds = null;
    _cacheDeniedServerIds = {};
    appLogger.d('MultiServerProvider: All connections cleared');
    safeNotifyListeners();
  }

  /// Check server health for all connected servers
  Future<void> checkServerHealth() async {
    await _serverManager.checkServerHealth();
    // notifyListeners() will be called automatically via status stream
  }

  /// Check all online servers for DVR/Live TV availability. Plex servers
  /// expose `/livetv/dvrs` (one entry per configured DVR with its own
  /// lineup); Jellyfin servers expose `/LiveTv/Channels` with a single
  /// flat channel list per server (synthesized into one [LiveTvServerInfo]
  /// with `dvrKey: 'jellyfin'` so the rest of the UI's per-DVR loop works
  /// uniformly).
  Future<void> checkLiveTvAvailability() async {
    if (isDisposed) return;
    final newLiveTvServers = <LiveTvServerInfo>[];

    // An expected server that is not online was never asked, so a "no Live TV"
    // result cannot speak for it. See [lastLiveTvCheckWasConclusive].
    final onlineNow = onlineServerIds.toSet();
    final expected = expectedServerIds;
    // `Iterable.every` is true on an empty iterable, which would make a check
    // that asked *no* server the most conclusive kind there is. That is not a
    // hypothetical: clearing the bound servers on a profile switch sets the
    // expected set to empty and schedules a check straight after, so a
    // remembered Live TV capability would be retired by a poll that spoke to
    // nobody. Nothing asked, nothing proven.
    var everyServerAnswered = expected.isNotEmpty && expected.every(onlineNow.contains);

    for (final serverId in onlineServerIds) {
      final genericClient = _serverManager.getClient(ServerId(serverId));
      if (genericClient == null) {
        everyServerAnswered = false;
        continue;
      }

      try {
        final liveTv = genericClient.liveTv;
        final dvrs = await liveTv.fetchDvrs();
        if (dvrs.isNotEmpty) {
          // Plex: one entry per DVR with its own lineup.
          for (final dvr in dvrs) {
            newLiveTvServers.add(LiveTvServerInfo(serverId: serverId, dvrKey: dvr.key, lineup: dvr.lineup, dvrs: dvrs));
          }
        } else if (await liveTv.isAvailable()) {
          // Jellyfin: no per-DVR partitioning; synthesize a single entry so
          // the rest of the UI's per-DVR loop works uniformly.
          newLiveTvServers.add(LiveTvServerInfo(serverId: serverId, dvrKey: 'jellyfin', lineup: null, dvrs: const []));
        }
      } catch (e) {
        everyServerAnswered = false;
        appLogger.d('LiveTV check failed for server $serverId', error: e);
      }
    }

    final filter = _visibleServerIds;
    final visibleLiveTvServers = filter == null
        ? newLiveTvServers
        : newLiveTvServers.where((s) => filter.contains(s.serverId)).toList();

    final hadLiveTv = _hasLiveTv;
    final wasConclusive = _lastLiveTvCheckWasConclusive;
    final oldServerIds = _liveTvServers.map((s) => '${s.serverId}\u0000${s.dvrKey}').toSet();
    final newServerIds = visibleLiveTvServers.map((s) => '${s.serverId}\u0000${s.dvrKey}').toSet();
    if (isDisposed) return;
    _liveTvServers
      ..clear()
      ..addAll(visibleLiveTvServers);
    _hasLiveTv = visibleLiveTvServers.isNotEmpty;
    _lastLiveTvCheckWasConclusive = everyServerAnswered;

    // Notify when availability changes, when the server set changes, or when a
    // check became conclusive. That third case looks like nothing happened —
    // no Live TV before, no Live TV now — but it is the moment a remembered
    // capability may finally be retired, so a listener has to hear about it.
    if (hadLiveTv != _hasLiveTv ||
        wasConclusive != _lastLiveTvCheckWasConclusive ||
        !oldServerIds.containsAll(newServerIds) ||
        !newServerIds.containsAll(oldServerIds)) {
      safeNotifyListeners();
    }
  }

  @override
  void dispose() {
    _statusSubscription?.cancel();
    super.dispose();
  }
}
