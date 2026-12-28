import 'dart:async';
import '../../media/ids.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../automation/automation_ids.dart';
import '../../automation/automation_screen.dart';
import '../../focus/focus_memory_tracker.dart';
import '../../focus/focusable_action_bar.dart';
import '../../focus/focusable_button.dart';
import '../../i18n/strings.g.dart';
import '../../media/live_tv_support.dart';
import '../../media/media_backend.dart';
import '../../media/media_server_client.dart';
import '../../models/livetv_channel.dart';
import '../../models/livetv_dvr.dart';
import '../../mixins/refreshable.dart';
import '../../mixins/tab_navigation_mixin.dart';
import '../../profiles/active_profile_provider.dart';
import '../../providers/multi_server_provider.dart';
import '../../services/livetv/plex_favorite_channels_service.dart';
import '../../services/settings_service.dart';
import '../../theme/mono_tokens.dart';
import '../../widgets/settings_builder.dart';
import '../../utils/app_logger.dart';
import '../../utils/desktop_window_padding.dart';
import '../../utils/error_message_utils.dart';
import '../../utils/formatters.dart';
import '../../utils/layout_constants.dart';
import '../../utils/platform_detector.dart';
import '../../utils/snackbar_helper.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/overlay_sheet.dart';
import '../../widgets/tv/tv_page_chip_bar.dart';
import '../../widgets/tv/tv_page_surface.dart';
import '../../widgets/tv/tv_unified_layout.dart';
import '../tv/tv_root_shell.dart';
import 'live_tv_favorites.dart';
import 'reorder_favorites_sheet.dart';
import 'tabs/guide_tab.dart';
import 'tabs/recordings_tab.dart';
import 'tabs/whats_on_tab.dart';
import '../../widgets/skeletons.dart';

enum LiveTvTab { guide, whatsOn, recordings }

class LiveTvScreen extends StatefulWidget {
  const LiveTvScreen({super.key});

  @override
  State<LiveTvScreen> createState() => _LiveTvScreenState();
}

class _LiveTvScreenState extends State<LiveTvScreen>
    with TickerProviderStateMixin, TabNavigationMixin
    implements FocusableTab {
  final _guideTabFocusNode = FocusNode(debugLabel: 'tab_chip_guide');
  final _whatsOnTabFocusNode = FocusNode(debugLabel: 'tab_chip_whats_on');
  final _recordingsTabFocusNode = FocusNode(debugLabel: 'tab_chip_recordings');
  final _guideTabKey = GlobalKey<GuideTabState>();
  final _whatsOnTabKey = GlobalKey<WhatsOnTabState>();
  final _recordingsTabKey = GlobalKey<RecordingsTabState>();

  /// Visible tabs in the current session. Recordings tab is included only
  /// when at least one Live TV server has `liveTvDvr` capability.
  List<LiveTvTab> _visibleTabs = [LiveTvTab.guide, LiveTvTab.whatsOn];

  // App bar action bar
  final _actionBarKey = GlobalKey<FocusableActionBarState>();

  /// Eigendom van de State, niet van de rij.
  ///
  /// `TvPageChipBar` zegt het zelf: een chiprij herbouwt bij elke
  /// filterwissel en bij elke binnenkomende gidspagina, en een node die onder
  /// de remote wordt herbouwd is een remote die nergens landt.
  final _chipNodes = FocusMemoryTracker();

  List<LiveTvChannel> _channels = [];
  bool _isLoading = true;
  String? _error;

  // Favorites
  bool _showFavoritesOnly = false;
  Set<String> _favoriteKeys = {};
  List<FavoriteChannel> _favoriteChannels = [];

  /// Source URI per Live TV server/DVR, built from machineIdentifier + EPG provider identifier.
  final Map<String, String> _favoriteSourceByLiveServer = {};
  final Map<String, String> _favoriteSourceByChannel = {};
  final Map<String, String> _favoriteStoreByLiveServer = {};
  final Map<String, String> _favoriteStoreByChannel = {};
  final Map<String, String> _favoriteStoreBySource = {};
  final Map<String, FavoriteChannelPersistenceMode> _favoriteModeByStore = {};

  /// The store behind each store key. Reading and writing go through this
  /// rather than through the client, because for Plex the two are not the same
  /// thing: the channels come from the server, the favorites from the account.
  final Map<String, LiveTvFavoritesStore> _favoriteStoreById = {};

  /// Which stores were read successfully, and in which resolution round.
  ///
  /// A `sharedFullList` write replaces the whole list at the other end, so it
  /// may only go out when this session has actually seen that list. Before the
  /// cut, a failed read quietly became an empty list and the next tap wrote
  /// that emptiness back over the real favorites.
  int _favoritesGeneration = 0;
  final Map<String, FavoriteStoreReadProof> _favoriteReadProofById = {};

  ActiveProfileProvider? _activeProfile;
  bool _wasBinding = false;

  /// Where a Plex server's favorites actually live. Null when this profile has
  /// no user-scoped Plex identity, and then Plex favorites are simply absent:
  /// no store, no star, no write.
  PlexFavoriteChannelsService? get _plexFavorites => context.read<PlexFavoriteChannelsService?>();

  /// Of de unified TV-shell al root-chrome boven dit scherm tekent.
  ///
  /// Niet `PlatformDetector.shouldUseSideNavigation`. Die vraagt "gebruikt dit
  /// platform zijnavigatie", en dat is op desktop nog steeds het juiste
  /// antwoord: daar hoort de app bar te blijven staan. De vraag die Live TV
  /// moet stellen is of er al een balk boven hem staat, en dat weet alleen de
  /// shell. `TvUnifiedCatalogScreen` (`:744`) en `TvCatalogHeaderBar` (`:72`)
  /// stellen hem al op precies deze manier.
  bool get _framedByShell => TvShellSurface.isPresent(context);

  /// The store for [client], wherever it lives. Jellyfin owns its own; Plex
  /// borrows one from the profile-scoped service.
  Future<LiveTvFavoritesStore?> _resolveFavoritesStore(MediaServerClient client) async {
    final own = client.liveTv.favorites;
    if (own != null) return own;
    if (client.backend != MediaBackend.plex) return null;
    return _plexFavorites?.resolveStore();
  }

  List<LiveTvChannel> get _filteredChannels => filterLiveTvChannelsForFavorites(
    channels: _channels,
    // Without a single store there are no favorites to filter down to, and the
    // setting that turns this on by default would leave an empty guide.
    favoritesOnly: _showFavoritesOnly && _anyFavoritesCapable,
    favorites: _favoriteChannels,
    sourceForChannel: _sourceForChannel,
  );

  String _liveServerScopeKey(LiveTvServerInfo serverInfo) => '${serverInfo.serverId}\u0000${serverInfo.dvrKey}';

  String _sourceForChannel(LiveTvChannel channel) {
    return channel.favoriteSource ?? _favoriteSourceByChannel[liveTvChannelScopeKey(channel)] ?? '';
  }

  String _favoriteKeyForChannel(LiveTvChannel channel) => favoriteChannelKey(_sourceForChannel(channel), channel.key);

  bool _isFavoriteChannel(LiveTvChannel channel) => _favoriteKeys.contains(_favoriteKeyForChannel(channel));

  /// Whether any store can hold favorites at all. Drives the filter and the
  /// reorder button: with a Jellyfin server present this stays true even when
  /// Plex has no scope, and then only the Plex channels are inert.
  bool get _anyFavoritesCapable => _favoriteStoreById.isNotEmpty;

  /// Whether this channel may be toggled right now.
  ///
  /// Deliberately not the same question as "is it favoritable": after a failed
  /// reread the last proven star stays on screen, but touching it would write a
  /// list nobody has seen.
  bool _canToggleFavorite(LiveTvChannel channel) => canToggleFavorite(
    channel,
    storeByChannel: _favoriteStoreByChannel,
    storeById: _favoriteStoreById,
    proofByStore: _favoriteReadProofById,
    generation: _favoritesGeneration,
  );

  void _refreshFavoriteKeys() {
    _favoriteKeys = _favoriteChannels.map((f) => f.stableKey).toSet();
  }

  @override
  List<FocusNode> get tabChipFocusNodes => [for (final tab in _visibleTabs) _focusNodeForTab(tab)];

  FocusNode _focusNodeForTab(LiveTvTab tab) => switch (tab) {
    LiveTvTab.guide => _guideTabFocusNode,
    LiveTvTab.whatsOn => _whatsOnTabFocusNode,
    LiveTvTab.recordings => _recordingsTabFocusNode,
  };

  @override
  void initState() {
    super.initState();
    suppressAutoFocus = true;
    _showFavoritesOnly = context.settingsRead(SettingsService.liveTvDefaultFavorites);
    initTabNavigation();
    _activeProfile = context.read<ActiveProfileProvider?>();
    _wasBinding = _activeProfile?.isBinding ?? false;
    _activeProfile?.addListener(_onProfileBindingChanged);
    _loadChannels();
  }

  @override
  void dispose() {
    _activeProfile?.removeListener(_onProfileBindingChanged);
    _guideTabFocusNode.dispose();
    _whatsOnTabFocusNode.dispose();
    _recordingsTabFocusNode.dispose();
    _chipNodes.dispose();
    disposeTabNavigation();
    super.dispose();
  }

  /// Pick up favorites once the Home-user binding lands.
  ///
  /// Before that moment there is no user-scoped token, so Plex has no store and
  /// no star. Only the falling edge counts, and the work happens off the
  /// callback: this fires inside the synchronous notify cascade, which has a
  /// documented ordering trap (see `main_screen.dart`).
  void _onProfileBindingChanged() {
    final isBindingNow = _activeProfile?.isBinding ?? false;
    final settled = _wasBinding && !isBindingNow;
    _wasBinding = isBindingNow;
    if (!settled || !mounted) return;
    unawaited(_loadFavorites(context.read<MultiServerProvider>()));
  }

  @override
  void onTabChanged() {
    if (!tabController.indexIsChanging) {
      super.onTabChanged();
      // Pause/resume timers based on active tab
      if (tabController.index >= _visibleTabs.length) return;
      switch (_visibleTabs[tabController.index]) {
        case LiveTvTab.guide:
          _whatsOnTabKey.currentState?.pauseRefresh();
          _recordingsTabKey.currentState?.pauseRefresh();
          _guideTabKey.currentState?.resumeRefresh();
        case LiveTvTab.whatsOn:
          _guideTabKey.currentState?.pauseRefresh();
          _recordingsTabKey.currentState?.pauseRefresh();
          _whatsOnTabKey.currentState?.resumeRefresh();
        case LiveTvTab.recordings:
          _guideTabKey.currentState?.pauseRefresh();
          _whatsOnTabKey.currentState?.pauseRefresh();
          _recordingsTabKey.currentState?.resumeRefresh();
      }
    }
  }

  LiveTvTab? get _currentTab {
    if (tabController.index < 0 || tabController.index >= _visibleTabs.length) return null;
    return _visibleTabs[tabController.index];
  }

  /// Tab-aware refresh handler bound to the AppBar refresh button.
  /// - Guide / What's On: server-side `reloadGuide` per DVR this profile
  ///   manages + client-side channel re-fetch. The re-fetch is for everyone.
  /// - Recordings: re-fetches scheduled recordings + rules.
  Future<void> _onRefresh() async {
    if (_currentTab == LiveTvTab.recordings) {
      await _recordingsTabKey.currentState?.reload();
      return;
    }
    await _serverReloadGuide();
    await _loadChannels();
  }

  /// Whether the active profile may have [server] reload its guide: a DVR on a
  /// server it owns.
  bool _canReloadGuide(MultiServerProvider multiServer, LiveTvServerInfo server) {
    final id = ServerId(server.serverId);
    return multiServer.getClientForServer(id)?.capabilities.liveTvDvr == true &&
        multiServer.serverManager.canManageServerMetadata(id);
  }

  Future<void> _serverReloadGuide() async {
    final multiServer = context.read<MultiServerProvider>();
    final futures = <Future<void>>[];
    for (final serverInfo in multiServer.liveTvServers) {
      final client = multiServer.getClientForServer(ServerId(serverInfo.serverId));
      if (client == null || !_canReloadGuide(multiServer, serverInfo)) continue;
      futures.add(_reloadGuideSafe(client, serverInfo.dvrKey));
    }
    if (futures.isEmpty) return;
    await Future.wait(futures);
    if (!mounted) return;
    showSnackBar(context, t.liveTv.guideReloadRequested);
  }

  Future<void> _reloadGuideSafe(MediaServerClient client, String dvrId) async {
    try {
      await client.liveTvDvr?.reloadGuide(dvrId);
    } catch (e) {
      // A refusal and transient errors are non-fatal — caller still
      // re-fetches client-side channels.
      appLogger.d('Reload guide failed for DVR $dvrId: $e');
    }
  }

  /// Whether the active profile may manage the recordings of [server]: a DVR
  /// on a connection of its own.
  bool _canManageRecordings(MultiServerProvider multiServer, LiveTvServerInfo server) {
    final client = multiServer.getClientForServer(ServerId(server.serverId));
    return client != null && client.capabilities.liveTvDvr && client.liveTvDvr?.canManageRecordings == true;
  }

  Future<void> _processRecordingRules() async {
    final multiServer = context.read<MultiServerProvider>();
    final futures = <Future<void>>[];
    for (final serverInfo in multiServer.liveTvServers) {
      final client = multiServer.getClientForServer(ServerId(serverInfo.serverId));
      if (client == null || !_canManageRecordings(multiServer, serverInfo)) continue;
      futures.add(_processRulesSafe(client));
    }
    if (futures.isEmpty) return;
    await Future.wait(futures);
    if (!mounted) return;
    showSnackBar(context, t.liveTv.rulesProcessRequested);
    await _recordingsTabKey.currentState?.reload();
  }

  Future<void> _processRulesSafe(MediaServerClient client) async {
    try {
      await client.liveTvDvr?.processRecordingRules();
    } catch (e) {
      appLogger.d('processRecordingRules failed: $e');
    }
  }

  /// Recompute visible tabs from the current MultiServerProvider state.
  /// Re-inits the tab controller when the visible set changes (matches the
  /// libraries-screen pattern at libraries_screen.dart:365).
  void _refreshVisibleTabs(MultiServerProvider multiServer) {
    final hasDvr = multiServer.liveTvServers.any((s) {
      final c = multiServer.getClientForServer(ServerId(s.serverId));
      return c != null && c.capabilities.liveTvDvr;
    });
    final newTabs = [LiveTvTab.guide, LiveTvTab.whatsOn, if (hasDvr) LiveTvTab.recordings];
    if (listEquals(_visibleTabs, newTabs)) return;
    final currentTab = tabController.index < _visibleTabs.length ? _visibleTabs[tabController.index] : null;
    disposeTabNavigation();
    _visibleTabs = newTabs;
    initTabNavigation();
    if (currentTab != null) {
      final newIndex = newTabs.indexOf(currentTab);
      if (newIndex >= 0) tabController.index = newIndex;
    }
  }

  /// Extracts enabled channel keys from DVR mappings, returning null if no DVR has mapping data.
  Set<String>? _extractEnabledChannelKeys(List<LiveTvDvr> dvrs) {
    final enabledKeys = <String>{};
    bool hasMappings = false;
    for (final dvr in dvrs) {
      if (dvr.channelMappings.isEmpty) continue;
      hasMappings = true;
      for (final m in dvr.channelMappings) {
        if (m.enabled == true && m.channelKey != null) {
          enabledKeys.add(m.channelKey!);
        }
      }
    }
    return hasMappings ? enabledKeys : null;
  }

  Set<String>? _extractEnabledChannelKeysForServerInfo(LiveTvServerInfo serverInfo) {
    final matching = serverInfo.dvrs.where((dvr) => dvr.key == serverInfo.dvrKey).toList();
    return _extractEnabledChannelKeys(matching.isNotEmpty ? matching : serverInfo.dvrs);
  }

  String? _sourceTitleForServerInfo(LiveTvServerInfo serverInfo) {
    for (final dvr in serverInfo.dvrs) {
      if (dvr.key == serverInfo.dvrKey) {
        return _nonEmpty(dvr.lineupTitle) ?? _nonEmpty(dvr.lineupURL) ?? _nonEmpty(dvr.lineup);
      }
    }
    return _nonEmpty(serverInfo.lineup);
  }

  String? _nonEmpty(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  Future<void> _loadChannels() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final multiServer = context.read<MultiServerProvider>();
      final liveTvServers = multiServer.liveTvServers;

      if (liveTvServers.isEmpty) {
        setState(() {
          _isLoading = false;
          _error = t.liveTv.noDvr;
        });
        return;
      }

      final allChannels = <LiveTvChannel>[];
      final seenChannels = <String>{};
      _favoriteSourceByLiveServer.clear();
      _favoriteSourceByChannel.clear();
      _favoriteStoreByLiveServer.clear();
      _favoriteStoreByChannel.clear();
      _favoriteStoreBySource.clear();
      _favoriteModeByStore.clear();
      _favoriteStoreById.clear();

      appLogger.d(
        'Live TV DVRs: ${liveTvServers.map((s) => '${s.serverId}/${s.dvrKey} lineup=${s.lineup}').join(', ')}',
      );

      // Build a set of enabled channel keys per Live TV DVR from cached DVR data.
      final enabledKeysByLiveServer = <String, Set<String>>{};
      for (final serverInfo in liveTvServers) {
        final enabledKeys = _extractEnabledChannelKeysForServerInfo(serverInfo);
        if (enabledKeys != null) {
          enabledKeysByLiveServer[_liveServerScopeKey(serverInfo)] = enabledKeys;
        }
      }

      for (final serverInfo in liveTvServers) {
        try {
          final genericClient = multiServer.getClientForServer(ServerId(serverInfo.serverId));
          if (genericClient == null) continue;

          final liveTv = genericClient.liveTv;
          final source = await liveTv.buildFavoriteChannelSource(lineup: serverInfo.lineup);
          final sourceTitle = _sourceTitleForServerInfo(serverInfo);
          // The store is asked for separately from the server: for Jellyfin it
          // is the same object, for Plex it comes from the account.
          final store = await _resolveFavoritesStore(genericClient);
          final storeKey = store?.favoriteStoreKey;
          final liveServerKey = _liveServerScopeKey(serverInfo);
          _favoriteSourceByLiveServer[liveServerKey] = source;
          if (store != null && storeKey != null) {
            _favoriteStoreById[storeKey] = store;
            _favoriteStoreByLiveServer[liveServerKey] = storeKey;
            _favoriteStoreBySource[source] = storeKey;
            _favoriteModeByStore[storeKey] = store.favoritePersistenceMode;
          }

          final channels = await genericClient.liveTv.fetchChannels(lineup: serverInfo.lineup);
          // Plex's DVR exposes a separate enabled-channel mapping; Jellyfin
          // already filters to subscribed channels server-side.
          final enabledKeys = enabledKeysByLiveServer[liveServerKey];
          appLogger.d(
            'Channels from ${serverInfo.dvrKey}: ${channels.length} channels (${enabledKeys?.length ?? 'all'} enabled)',
          );
          for (final channel in channels) {
            if (enabledKeys != null && !enabledKeys.contains(channel.key)) continue;
            final scopedChannel = channel.copyWith(
              liveDvrKey: serverInfo.dvrKey,
              liveTvSourceTitle: sourceTitle,
              favoriteSource: source,
              favoriteStoreKey: storeKey,
            );
            final dedupKey = liveTvChannelScopeKey(scopedChannel);
            if (seenChannels.add(dedupKey)) {
              final scopeKey = liveTvChannelScopeKey(scopedChannel);
              _favoriteSourceByChannel[scopeKey] = source;
              // A channel without a store key is a channel that cannot be
              // favorited. Leaving the entry out is what says so.
              if (storeKey != null) _favoriteStoreByChannel[scopeKey] = storeKey;
              allChannels.add(scopedChannel);
            }
          }
        } catch (e) {
          appLogger.e('Failed to load channels from server ${serverInfo.serverId}', error: e);
        }
      }

      allChannels.sort((a, b) {
        final aNum = double.tryParse(a.number ?? '') ?? 999999;
        final bNum = double.tryParse(b.number ?? '') ?? 999999;
        return aNum.compareTo(bNum);
      });

      if (!mounted) return;

      appLogger.d('Live TV: loaded ${allChannels.length} channels');

      setState(() {
        _channels = allChannels;
        _isLoading = false;
      });

      _refreshVisibleTabs(multiServer);

      // Load favorites by backend store: Plex is cloud/account-scoped, Jellyfin per server.
      unawaited(_loadFavorites(multiServer));

      if (allChannels.isNotEmpty && PlatformDetector.shouldUseSideNavigation(context)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _focusCurrentTab();
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _error = friendlyError(e, context: t.liveTv.title);
        });
      }
    }
  }

  Future<void> _loadFavorites(MultiServerProvider multiServer) async {
    // A new resolution round. Read proof from the previous one does not carry
    // over: identities may have been reshuffled in between.
    final generation = ++_favoritesGeneration;
    try {
      _favoriteSourceByLiveServer.clear();
      _favoriteStoreBySource.clear();
      _favoriteModeByStore.clear();
      _favoriteStoreById.clear();
      _favoriteReadProofById.clear();
      final merged = <FavoriteChannel>[];
      final fetchedStores = <String>{};
      final seenFavorites = <String>{};
      for (final serverInfo in multiServer.liveTvServers) {
        final client = multiServer.getClientForServer(ServerId(serverInfo.serverId));
        if (client == null) continue;
        final liveTv = client.liveTv;
        final source = await liveTv.buildFavoriteChannelSource(lineup: serverInfo.lineup);
        final store = await _resolveFavoritesStore(client);
        final liveServerKey = _liveServerScopeKey(serverInfo);
        _favoriteSourceByLiveServer[liveServerKey] = source;
        if (store == null) continue;
        final storeKey = store.favoriteStoreKey;
        _favoriteStoreById[storeKey] = store;
        _favoriteStoreByLiveServer[liveServerKey] = storeKey;
        _favoriteStoreBySource[source] = storeKey;
        _favoriteModeByStore[storeKey] = store.favoritePersistenceMode;
        if (!fetchedStores.add(storeKey)) continue;
        // Per store, so one unreachable store does not take the others with it.
        try {
          final serverFavorites = await store.fetchFavoriteChannels();
          _favoriteReadProofById[storeKey] = FavoriteStoreReadProof(generation: generation, store: store);
          for (final favorite in serverFavorites) {
            _favoriteStoreBySource[favorite.source] = storeKey;
            if (seenFavorites.add(favorite.stableKey)) merged.add(favorite);
          }
        } catch (e) {
          // No proof, so no full-list write for this store until a read works.
          appLogger.e('Failed to read favorites from $storeKey', error: e);
        }
      }

      if (!mounted) return;
      setState(() {
        _favoriteChannels = merged;
        _refreshFavoriteKeys();
      });
      appLogger.d('Live TV: loaded ${merged.length} favorite channels');
    } catch (e) {
      appLogger.e('Failed to load favorite channels', error: e);
    }
  }

  void _toggleFavoritesFilter() {
    setState(() {
      _showFavoritesOnly = !_showFavoritesOnly;
    });
  }

  void _toggleFavorite(LiveTvChannel channel) {
    // No store, or a store this round has not read: the star stays as it is
    // rather than starting a write that would overwrite an unseen list.
    if (!_canToggleFavorite(channel)) return;

    final source = _sourceForChannel(channel);
    final favoriteKey = favoriteChannelKey(source, channel.key);
    final storeKey = favoriteStoreKeyForChannel(channel, storeByChannel: _favoriteStoreByChannel);
    if (storeKey != null) _favoriteStoreBySource[source] = storeKey;

    setState(() {
      if (_favoriteKeys.contains(favoriteKey)) {
        _favoriteChannels = _favoriteChannels.where((f) => f.id != channel.key || f.source != source).toList();
      } else {
        _favoriteChannels = [..._favoriteChannels, FavoriteChannel.fromLiveTvChannel(channel, source)];
      }
      _refreshFavoriteKeys();
    });

    _persistFavorites();
  }

  void _showReorderFavorites() {
    final channelMap = {for (final c in _channels) _favoriteKeyForChannel(c): c};

    OverlaySheetController.showAdaptive(
      context,
      builder: (sheetContext) => ReorderFavoritesSheet(
        favorites: List.from(_favoriteChannels),
        channelMap: channelMap,
        onReorder: (reordered) {
          setState(() {
            _favoriteChannels = reordered;
            _refreshFavoriteKeys();
          });
          _persistFavorites();
        },
        onRemove: (removed) {
          setState(() {
            _favoriteChannels = _favoriteChannels.where((f) => f.stableKey != removed.stableKey).toList();
            _refreshFavoriteKeys();
          });
          _persistFavorites();
        },
      ),
    );
  }

  void _persistFavorites() {
    final multiServer = context.read<MultiServerProvider>();
    final byStore = groupFavoritesByStore(favorites: _favoriteChannels, storeBySource: _favoriteStoreBySource);
    final writtenStores = <String>{};
    for (final serverInfo in multiServer.liveTvServers) {
      final client = multiServer.getClientForServer(ServerId(serverInfo.serverId));
      if (client == null) continue;
      final liveServerKey = _liveServerScopeKey(serverInfo);
      final storeKey = _favoriteStoreByLiveServer[liveServerKey];
      if (storeKey == null || !writtenStores.add(storeKey)) continue;
      // The store owns the list, so it is also what decides how a write is
      // shaped and where it goes.
      final store = _favoriteStoreById[storeKey];
      if (store == null) continue;
      // The list this write replaces has to be one we have actually seen.
      if (!mayWriteFavorites(store: store, generation: _favoritesGeneration, proof: _favoriteReadProofById[storeKey])) {
        appLogger.w('Skipping favorites write for $storeKey: no successful read in this round');
        continue;
      }
      final source = _favoriteSourceByLiveServer[liveServerKey];
      if (source == null) continue; // not yet resolved, the next toggle catches up
      final channels = favoritePayload(
        mode: store.favoritePersistenceMode,
        forStore: byStore[storeKey] ?? const <FavoriteChannel>[],
        source: source,
      );
      unawaited(_writeFavorites(store, storeKey, channels, multiServer));
    }
  }

  /// Write, and when that fails let the truth come from the server rather than
  /// from the optimistic state.
  ///
  /// The order matters. The toggle already moved the UI; a failed write says
  /// so; a successful reread then decides what is actually there. If the reread
  /// fails too, the last proven list stays on screen and its read proof is
  /// dropped, so the star is still visible but no longer touchable. Falling
  /// back to an empty list here is exactly how favorites get erased.
  Future<void> _writeFavorites(
    LiveTvFavoritesStore store,
    String storeKey,
    List<FavoriteChannel> channels,
    MultiServerProvider multiServer,
  ) async {
    try {
      await store.setFavoriteChannels(channels);
    } catch (e) {
      appLogger.e('Failed to save favorite channels for $storeKey', error: e);
      _favoriteReadProofById.remove(storeKey);
      if (mounted) {
        showErrorSnackBar(context, t.liveTv.favoritesSaveFailed);
        setState(() {});
      }
      await _loadFavorites(multiServer);
    }
  }

  void _focusCurrentTab() {
    if (tabController.index < _visibleTabs.length) {
      switch (_visibleTabs[tabController.index]) {
        case LiveTvTab.guide:
          _guideTabKey.currentState?.focusContent();
        case LiveTvTab.whatsOn:
          _whatsOnTabKey.currentState?.focusFirstHub();
        case LiveTvTab.recordings:
          _recordingsTabKey.currentState?.focusContent();
      }
    }
    setState(() {
      suppressAutoFocus = false;
    });
  }

  @override
  void focusActiveTabIfReady() => _focusCurrentTab();

  String _getTabLabel(LiveTvTab tab) {
    return switch (tab) {
      LiveTvTab.guide => t.liveTv.guide,
      LiveTvTab.whatsOn => t.liveTv.whatsOn,
      LiveTvTab.recordings => t.liveTv.recordings,
    };
  }

  List<Widget> _buildTabChipItems() {
    return [
      for (int i = 0; i < _visibleTabs.length; i++) ...[
        if (i > 0) const SizedBox(width: 22),
        buildTabChip(
          _getTabLabel(_visibleTabs[i]),
          i,
          onSelectWhenActive: _focusCurrentTab,
          onNavigateDown: _focusCurrentTab,
          onNavigateToActions: () => _actionBarKey.currentState?.requestFocusOnFirst(),
        ),
      ],
    ];
  }

  /// De ene secundaire laag van PB-8, in de capsuletaal van mockup 17.
  ///
  /// Drie tabs en vier acties op één rij. De tabs dragen `selected` op de
  /// actieve; de acties dragen hem alleen wanneer ze een aan-uitstand hebben,
  /// en dat is er precies één: het favorietenfilter. Een outline op
  /// "Herladen" zou lezen als "herladen staat aan".
  ///
  /// De acties komen uit `_actionBarActions`, dezelfde lijst die de desktop-app
  /// bar krijgt, zodat de condities niet op twee plekken uit elkaar kunnen
  /// lopen. Alleen de presentatie verschilt.
  Widget _buildTvChipBar(BuildContext context) {
    final isRecordings = _currentTab == LiveTvTab.recordings;

    final chips = <TvPageChip>[
      for (var i = 0; i < _visibleTabs.length; i++)
        TvPageChip(
          key: 'liveTvTab_${_visibleTabs[i].name}',
          label: _getTabLabel(_visibleTabs[i]),
          selected: tabController.index == i,
          onSelect: () {
            if (tabController.index == i) {
              _focusCurrentTab();
              return;
            }
            setState(() => tabController.index = i);
          },
        ),
      for (final action in _actionBarActions(isRecordings))
        TvPageChip(
          key: _chipKeyForAction(action),
          label: action.tooltip ?? '',
          icon: action.icon,
          // `_toggleFavoritesFilter` is de enige actie met een stand, en de
          // stand staat al in `_showFavoritesOnly`.
          selected: action.onPressed == _toggleFavoritesFilter && _showFavoritesOnly,
          onSelect: action.onPressed,
        ),
    ];

    // De rij is bijgewerkt voordat de nodes zijn opgeruimd, dus een chip die
    // net verdween neemt zijn node mee. Een gefocuste node weggooien geeft de
    // primaire focus terug aan de omsluitende scope: een rij waar de remote
    // niet in kan bewegen en niet uit kan komen. Dezelfde reden waarom
    // TvRootShell en de bibliothekenkiezer allebei prunen.
    _chipNodes.pruneExcept({for (final chip in chips) chip.key});

    return SizedBox(
      height: TvPageChipBar.heightFor(context),
      child: TvPageChipBar(
        singleLine: true,
        nodes: _chipNodes,
        automationInstance: 'liveTv',
        chips: chips,
        // UP uit de rij is de weg naar de topnav, en dat is dezelfde weg die
        // `onTabBarBack` altijd al liep: op TV betekent `focusSidebar` de
        // topnav (zie de doc van TvRootShell).
        onExitUp: onTabBarBack,
        onExitDown: _focusCurrentTab,
      ),
    );
  }

  /// Een stabiele sleutel per actie, afgeleid van wat de actie doet en niet van
  /// zijn positie. De rij krimpt en groeit met de condities, en een
  /// indexsleutel zou de focusnode van de ene actie aan de andere geven.
  String _chipKeyForAction(FocusableAction action) {
    final handler = action.onPressed;
    if (handler == _toggleFavoritesFilter) return 'liveTvAction_favorites';
    if (handler == _showReorderFavorites) return 'liveTvAction_reorder';
    if (handler == _processRecordingRules) return 'liveTvAction_rules';
    return 'liveTvAction_refresh';
  }

  /// Mockup 17's stille regel onder de titel: waar de zenders vandaan komen,
  /// en hoeveel het er zijn.
  ///
  /// De bronnamen komen uit de zenders zelf (`liveTvSourceTitle`, gezet in
  /// `_loadChannels`), niet uit een tweede bevraging van de servers: het is
  /// dezelfde informatie en een tweede bron ervoor zou een tweede antwoord
  /// kunnen geven. De teller telt wat de gids werkelijk toont, dus met het
  /// favorietenfilter aan telt hij de gefilterde lijst.
  ///
  /// Null wanneer er niets te melden valt. Nul zenders is geen "0 zenders" maar
  /// een lege staat, en die tekent `_buildLiveTvBody` al.
  String? _tvHeaderSubtitle() {
    final channels = _filteredChannels;
    if (channels.isEmpty) return null;
    final sources = <String>{
      for (final channel in channels)
        if (channel.liveTvSourceTitle != null && channel.liveTvSourceTitle!.isNotEmpty) channel.liveTvSourceTitle!,
    };
    return toBulletedString([
      ...sources,
      channels.length == 1 ? t.liveTv.oneChannel : t.liveTv.channelCount(count: channels.length),
    ]);
  }

  /// De kop van mockup 17: de paginanaam op de tokens die elke andere
  /// TV-pagina gebruikt, links uitgelijnd op de canonieke pagina-inset.
  ///
  /// Geen `TvPageSurface`. Die wikkelt zijn kind in een `SingleChildScrollView`
  /// of geeft het `Expanded`, en stempelt `AutomationIds.myPleyaSectionContent`
  /// op de kolom: alle drie horen bij een geneste Mijn Pleya-pagina en Live TV
  /// is een bestemmingsroot. Wat wel gedeeld wordt zijn de tokens, zodat de kop
  /// op dezelfde regel begint als die van Films, Series en Mijn Pleya.
  Widget _buildTvPageHeader(BuildContext context) {
    final scale = TvLayoutConstants.scaleOf(context);
    final tk = tokens(context);
    final subtitle = _tvHeaderSubtitle();
    return Padding(
      padding: EdgeInsets.fromLTRB(
        TvTopNavLayout.pageInset * scale,
        TvTopNavLayout.contentGap * scale,
        TvTopNavLayout.pageInset * scale,
        TvMyPleyaLayout.titleGap * scale,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t.liveTv.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tk.text,
                    fontSize: TvMyPleyaLayout.pageTitleFontSize * scale,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
                if (subtitle != null) ...[
                  SizedBox(height: TvMyPleyaLayout.tileTitleSubtitleGap * scale),
                  Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: tvPageBodyStyle(context)),
                ],
              ],
            ),
          ),
          _buildTvChipBar(context),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final useSideNav = PlatformDetector.shouldUseSideNavigation(context);

    // LIVE1. Binnen de unified TV-shell tekent de topnav de root-chrome, en
    // een tweede balk eronder is precies het defect. De `Scaffold` blijft
    // staan, transparant en zonder app bar: hij is de `Material`-voorouder
    // waar de tabs, de tegels en elke `InkWell` eronder op rekenen, en hem
    // weghalen zou een tweede, grotere wijziging zijn dan deze taak vraagt.
    if (_framedByShell) {
      return AutomationScreen(
        id: AutomationIds.screenLiveTv,
        readiness: () => _isLoading ? const AutomationReadiness.loading('channels') : const AutomationReadiness.ready(),
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildTvPageHeader(context),
              Expanded(child: _buildLiveTvBody(theme, useSideNav, drawTabRow: false)),
            ],
          ),
        ),
      );
    }

    final isRecordings = _currentTab == LiveTvTab.recordings;
    return Scaffold(
      appBar: AppBar(
        title: useSideNav ? Row(children: _buildTabChipItems()) : Text(t.liveTv.title),
        actions: DesktopAppBarHelper.buildAdjustedActions([
          FocusableActionBar(
            key: _actionBarKey,
            onNavigateLeft: () => getTabChipFocusNode(tabCount - 1).requestFocus(),
            onNavigateDown: _focusCurrentTab,
            actions: _actionBarActions(isRecordings),
          ),
        ]),
      ),
      // Bottom only: keeps the lists clear of the floating Liquid Glass tab
      // bar (the inset is 0 without it) and hands them a zero inset.
      body: SafeArea(top: false, left: false, right: false, child: _buildLiveTvBody(theme, useSideNav)),
    );
  }

  /// De vier app bar-acties, als lijst in plaats van inline.
  ///
  /// Hier uitgelicht omdat Task 3 dezelfde vier in de capsulerij nodig heeft
  /// en twee kopieën van dezelfde condities uit elkaar gaan lopen.
  List<FocusableAction> _actionBarActions(bool isRecordings) => [
    // Geen store betekent nergens favorieten, dus het filter zou de gids
    // alleen maar leegmaken.
    if (!isRecordings && _anyFavoritesCapable)
      FocusableAction(
        icon: _showFavoritesOnly ? Symbols.star_rounded : Symbols.star_outline_rounded,
        iconFill: _showFavoritesOnly ? 1.0 : 0.0,
        tooltip: t.liveTv.favorites,
        onPressed: _toggleFavoritesFilter,
      ),
    if (!isRecordings && _anyFavoritesCapable && _showFavoritesOnly && _favoriteChannels.length > 1)
      FocusableAction(
        icon: Symbols.swap_vert_rounded,
        tooltip: t.liveTv.reorderFavorites,
        onPressed: _showReorderFavorites,
      ),
    if (isRecordings &&
        context.select((MultiServerProvider p) => p.liveTvServers.any((s) => _canManageRecordings(p, s))))
      FocusableAction(
        icon: Symbols.bolt_rounded,
        tooltip: t.liveTv.processRecordingRules,
        onPressed: _processRecordingRules,
      ),
    FocusableAction(
      icon: Symbols.refresh_rounded,
      tooltip:
          !isRecordings && context.select((MultiServerProvider p) => p.liveTvServers.any((s) => _canReloadGuide(p, s)))
          ? t.liveTv.reloadGuide
          : t.common.refresh,
      onPressed: _onRefresh,
    ),
  ];

  Widget _buildTabContent(LiveTvTab tab, List<LiveTvChannel> guideChannels) {
    return switch (tab) {
      LiveTvTab.guide => GuideTab(
        key: _guideTabKey,
        channels: guideChannels,
        isFavoriteChannel: _isFavoriteChannel,
        onToggleFavorite: _toggleFavorite,
        canToggleFavorite: _canToggleFavorite,
        onNavigateUp: focusTabBar,
        onBack: onTabBarBack,
      ),
      LiveTvTab.whatsOn => WhatsOnTab(
        key: _whatsOnTabKey,
        channels: _channels,
        onNavigateUp: focusTabBar,
        onBack: onTabBarBack,
      ),
      LiveTvTab.recordings => RecordingsTab(key: _recordingsTabKey, onNavigateUp: focusTabBar, onBack: onTabBarBack),
    };
  }

  Widget _buildLiveTvBody(ThemeData theme, bool useSideNav, {bool drawTabRow = true}) {
    if (_isLoading) {
      return ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: List.generate(6, (_) => const SkeletonListTile()),
      );
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: .min,
          children: [
            AppIcon(Symbols.error_rounded, size: 48, color: theme.colorScheme.error),
            const SizedBox(height: 16),
            Text(_error!, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 16),
            FocusableButton(
              autofocus: true,
              onPressed: _loadChannels,
              child: FilledButton.icon(
                onPressed: _loadChannels,
                icon: const AppIcon(Symbols.refresh_rounded),
                label: Text(t.common.retry),
              ),
            ),
          ],
        ),
      );
    }
    if (_channels.isEmpty && !_visibleTabs.contains(LiveTvTab.recordings)) {
      return Center(child: Text(t.liveTv.noChannels));
    }

    final guideChannels = _filteredChannels;

    return Column(
      children: [
        // De rij staat hier alleen waar de kop hem niet al draagt: op mobiel
        // (geen zijnavigatie, dus de app bar-title is de paginanaam) en niet
        // binnen de shell, waar `_buildTvPageHeader` hem meeneemt.
        if (drawTabRow && !useSideNav)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            alignment: .centerLeft,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: _buildTabChipItems()),
            ),
          ),
        Expanded(
          child: TabBarView(
            controller: tabController,
            children: [for (final tab in _visibleTabs) _buildTabContent(tab, guideChannels)],
          ),
        ),
      ],
    );
  }
}
