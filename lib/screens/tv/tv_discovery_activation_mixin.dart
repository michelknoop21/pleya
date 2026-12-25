/// The activation path a Films or Series *landing* card shares with the
/// fase-5 catalog grid (`tv_unified_catalog_screen.dart`'s own `_activate`):
/// hand the whole [UnifiedMediaGroup] to `activateUnifiedMediaGroup`, which is
/// the one place hoofdstuk 4.4 allows a concrete `serverId:itemId` to be
/// chosen. No ranking, no representative-source shortcut, no second picker —
/// and no second copy of this wiring either, which is what a mixin is for
/// instead of pasting the fase-5 screen's version into two more files.
///
/// ## What differs from the fase-5 catalog's own activation
///
/// The catalog page scopes `catalogServerIds` to the libraries its own merge
/// is paging — the servers it can honestly claim to have already checked. A
/// discovery landing has no paging cursor to ask; its rows come from whatever
/// `DiscoverProvider` already fetched from every visible, online server, so
/// that visible/online set — not a catalog's `participatingLibraries` — is the
/// honest claim here. `resolveMoreSources` still exists to widen it exactly
/// like the catalog's does (hoofdstuk 14.5): a duplicate on a library
/// discovery never surfaced is not visible from either page's own fetch.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../media/ids.dart';
import '../../media/media_backend.dart';
import '../../media/media_kind.dart';
import '../../media/unified/source_availability.dart';
import '../../media/unified/unified_media_group.dart';
import '../../media/unified/unified_route_context.dart';
import '../../navigation/tv/tv_navigation_coordinator.dart';
import '../../profiles/active_profile_provider.dart';
import '../../providers/hidden_libraries_provider.dart';
import '../../providers/discover_provider.dart';
import '../../providers/multi_server_provider.dart';
import '../../providers/offline_mode_provider.dart';
import '../../services/api_cache.dart';
import '../../services/settings_service.dart';
import '../../services/unified_catalog/source_resolver.dart';
import '../../utils/continue_watching_order.dart' show continueWatchingItemOf;
import '../../utils/platform_detector.dart';
import 'tv_media_source_picker_route.dart';
import 'tv_unified_context_actions.dart';
import 'tv_unified_context_menu.dart';
import 'tv_unified_activation.dart';

mixin TvDiscoveryActivationMixin<T extends StatefulWidget> on State<T> {
  SourceAllResolver? _resolver;
  String? _resolverProfileId;

  Future<void> activateDiscoveryGroup(
    UnifiedMediaGroup group, {
    VoidCallback? onManageServers,
    // Both default to the fase-6 discovery landing's own original call
    // shape — details intent, no direct-play — so this stays a pure
    // signature addition. The TV Home hero (hoofdstuk 9.5) is the first
    // caller to pass `intent: play, playDirectly: true` for its Afspelen
    // pill, since a hero press means "start this now", not "open the
    // details" the way a discovery tile press does.
    UnifiedActivationIntent intent = UnifiedActivationIntent.details,
    bool playDirectly = false,
    bool forceDetails = false,
    bool restartFromBeginning = false,
    // HERO7: the row this card sits in, so a pop back from the route this
    // opens can put the remote back on it (`TvFocusRestoreTarget.containerId`).
    // Null for a surface with no rows of its own to disambiguate.
    String? containerId,
  }) async {
    await activateUnifiedMediaGroup(
      context,
      group: group,
      intent: intent,
      playDirectly: playDirectly,
      forceDetails: forceDetails,
      restartFromBeginning: restartFromBeginning,
      restoreTarget: TvFocusRestoreTarget(itemId: group.groupId, containerId: containerId),
      environment: _buildEnvironment(group, onManageServers: onManageServers),
      // I19: the existing post-edit refresh path — `DiscoverProvider.updateItem`
      // re-fetches one item and swaps it into on-deck/hubs, then notifies —
      // is exactly the incremental refresh a player return needs. No second
      // eventbus: `TvHomeProjectionProvider` and `TvDiscoveryLandingProvider`
      // already re-project on every `DiscoverProvider` notification, so the
      // one call here is what reaches Home, both landings and Search alike.
      onPlaybackReturned: (item) =>
          unawaited(context.read<DiscoverProvider>().updateItem(item.id, serverId: item.serverId)),
    );
  }

  /// A short Select on a card in Verder kijken, on Home and in the full
  /// overview.
  ///
  /// On Apple TV a film starts at its saved position (DEC-XXX). An episode
  /// keeps following Episode Action, and Android TV keeps opening the film
  /// page: the decision names Apple TV only. The page stays one long press
  /// away, under "More info", and the Continue Watching setting "details"
  /// still opens it. That one is read here too, so a source picker asks for
  /// what really follows.
  ///
  /// A film with no reachable server keeps the details route, because that
  /// one opens a copy on this device or says which server is down.
  Future<void> activateContinueWatchingGroup(
    UnifiedMediaGroup group, {
    String? containerId,
    VoidCallback? onManageServers,
  }) {
    final plays =
        PlatformDetector.isAppleTV() &&
        continueWatchingItemOf(group).kind == MediaKind.movie &&
        SettingsService.instanceOrNull?.read(SettingsService.continueWatchingAction) !=
            ContinueWatchingAction.details &&
        group.sources.any((source) => unifiedSourceAvailability(source, _serverHealth()).isUsable);
    return activateDiscoveryGroup(
      group,
      intent: plays ? UnifiedActivationIntent.play : UnifiedActivationIntent.details,
      playDirectly: plays,
      containerId: containerId,
      onManageServers: onManageServers,
    );
  }

  UnifiedServerHealth _serverHealth() {
    final manager = context.read<MultiServerProvider>().serverManager;
    return unifiedServerHealth(isOnline: manager.isServerOnline, authErrorServerIds: manager.authErrorServerIds);
  }

  /// Hoofdstuk 23's "Bron wijzigen" menu action, on the same environment
  /// [activateDiscoveryGroup] builds — forces the picker open rather than
  /// letting a preferred server or a lone usable source skip it.
  Future<void> _changeSourceFromDiscoveryMenu(UnifiedMediaGroup group, {VoidCallback? onManageServers}) async {
    await chooseSourceForUnifiedMediaGroup(
      context,
      group: group,
      isOffline: context.read<OfflineModeProvider?>()?.isOffline ?? false,
      environment: _buildEnvironment(group, onManageServers: onManageServers),
      onPlaybackReturned: (item) =>
          unawaited(context.read<DiscoverProvider>().updateItem(item.id, serverId: item.serverId)),
    );
  }

  /// What [activateDiscoveryGroup] and [_changeSourceFromDiscoveryMenu] agree
  /// the world looks like right now — pulled out because the menu's "Bron
  /// wijzigen" needs the identical environment, not a second read of server
  /// health that could disagree with the one activation used a frame earlier.
  UnifiedActivationEnvironment _buildEnvironment(UnifiedMediaGroup group, {VoidCallback? onManageServers}) {
    final multiServer = context.read<MultiServerProvider>();
    final manager = multiServer.serverManager;
    final health = _serverHealth();
    return buildUnifiedActivationEnvironment(
      group: group,
      health: health,
      catalogServerIds: {
        for (final serverId in manager.serverIds)
          if (manager.isServerVisible(ServerId(serverId))) serverId,
      },
      // The provider notifies on every server health change, matching the
      // fase-5 catalog's own use of it for hoofdstuk 14.4.
      availabilityRevision: multiServer,
      resolver: _sourceResolver(multiServer),
      onManageServers: onManageServers,
    );
  }

  /// The hoofdstuk 12.8 fan-out, built once per profile — same caching
  /// rationale as the fase-5 catalog's own resolver: rebuilding it per
  /// activation would throw away its positive/negative cache between titles.
  /// The hoofdstuk 23 context menu for [group], on the same live health read
  /// activation uses.
  ///
  /// It sits next to [activateDiscoveryGroup] rather than in the menu file
  /// because the two share exactly one thing — "what does the world look like
  /// right now" — and that is worth having in one place per surface. What the
  /// menu then *does* with that is entirely its own.
  Future<void> openDiscoveryContextMenu(
    UnifiedMediaGroup group, {
    bool isInContinueWatching = false,
    String? containerId,
    VoidCallback? onChanged,
    TvContextMenuExtraAction? extraAction,
    VoidCallback? onManageServers,
  }) async {
    final health = _serverHealth();
    await showTvUnifiedContextMenu(
      context,
      group: group,
      availabilityFor: (source) => unifiedSourceAvailability(source, health),
      isInContinueWatching: isInContinueWatching,
      isOffline: context.read<OfflineModeProvider?>()?.isOffline ?? false,
      onChanged: onChanged,
      extraAction: extraAction,
      onNavigate: (action) => switch (action) {
        UnifiedNavigationAction.playOrResume => activateDiscoveryGroup(
          group,
          intent: UnifiedActivationIntent.play,
          playDirectly: true,
          onManageServers: onManageServers,
        ),
        UnifiedNavigationAction.playFromBeginning => activateDiscoveryGroup(
          group,
          intent: UnifiedActivationIntent.play,
          playDirectly: true,
          restartFromBeginning: true,
          onManageServers: onManageServers,
        ),
        UnifiedNavigationAction.moreInfo => activateDiscoveryGroup(
          group,
          forceDetails: true,
          containerId: containerId,
          onManageServers: onManageServers,
        ),
        UnifiedNavigationAction.changeSource => _changeSourceFromDiscoveryMenu(group, onManageServers: onManageServers),
      },
    );
  }

  SourceAllResolver? _sourceResolver(MultiServerProvider multiServer) {
    final profileId = context.read<ActiveProfileProvider>().activeId;
    if (profileId == null) return null;
    if (_resolver != null && _resolverProfileId == profileId) return _resolver;
    _resolverProfileId = profileId;
    final manager = multiServer.serverManager;
    final hiddenLibraries = context.read<HiddenLibrariesProvider>();
    return _resolver = SourceAllResolver(
      profileId: profileId,
      // A19: the denominator is the profile's topology, not the live client
      // map. `eligibleSourceServers` documents why an expected server without
      // a client has to stay in the list instead of quietly leaving coverage
      // complete.
      serversFor: () => eligibleSourceServers(
        expectedServerIds: multiServer.expectedServerIds,
        visibleServerIds: multiServer.serverIds,
        clientFor: manager.getClient,
        isOnline: manager.isServerOnline,
        authErrorServerIds: manager.authErrorServerIds,
      ),
      // Library visibility, read live: the resolver is cached per profile and
      // must see a hide that lands after it was built. Server visibility is
      // already closed by the `isServerVisible` guard above; this closes the
      // other half, so a hidden library on a visible server cannot come back
      // as a picker row.
      hiddenLibraryKeysFor: () => hiddenLibraries.hiddenLibraryKeys,
      cache: ApiCache.forBackend(MediaBackend.plex),
    );
  }
}
