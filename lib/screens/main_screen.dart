import '../providers/unified_catalogs.dart';
import 'tv/tv_unified_catalog_screen.dart';
import '../providers/local_library_provider.dart';
import 'home/mobile_catalog_screen.dart';
import '../providers/watchlist_provider.dart';
import 'watchlist_screen.dart';
import 'my_pleya_screen.dart';
import 'dart:async';
import '../automation/automation_event_log.dart';
import '../automation/automation_route_state.dart';
import '../automation/automation_ids.dart';
import '../automation/automation_navigation_hooks.dart';
import '../automation/automation_screen.dart';
import '../automation/pleya_verify.dart';
import '../media/ids.dart';
import '../focus/focus_memory_tracker.dart';
import '../navigation/main_screen_scope.dart';
import '../services/account_ui_actions.dart';
import '../navigation/tv/tv_destination.dart';
import '../navigation/tv/tv_live_tv_capability.dart';
import '../navigation/tv/tv_content_focus_authority.dart';
import '../navigation/tv/tv_content_route_registry.dart';
import '../navigation/tv/tv_navigation_coordinator.dart';
import '../navigation/tv/tv_ring_settle.dart';
import '../widgets/settings/settings_studio_theme.dart' show kTvSettingsTopNav;
import 'tv/sections/tv_servers_page.dart';
import '../navigation/tv/tv_nested_surface.dart';
import 'tv/tv_movies_screen.dart';
import 'tv/tv_series_screen.dart';
import 'tv/tv_my_pleya_navigator.dart';
import 'tv/tv_my_pleya_screen.dart';
import 'tv/tv_my_pleya_sections.dart';
import 'tv/tv_root_shell.dart';
import '../navigation/sidebar_focus_coordinator.dart';
import 'dart:io' show Platform, exit;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show HardwareKeyboard, KeyDownEvent, KeyRepeatEvent, KeyUpEvent, LogicalKeyboardKey;
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';
import '../i18n/strings.g.dart';
import '../services/app_exit_service.dart';
import '../services/tvos_system_navigation_service.dart';
import '../services/android_update_check.dart';
import '../services/update_service.dart';
import '../utils/app_logger.dart';
import '../utils/haptics.dart';
import '../widgets/auth_error_banner.dart';
import '../utils/media_navigation_helper.dart';
import '../utils/provider_extensions.dart';
import '../utils/platform_detector.dart';
import '../utils/snackbar_helper.dart';
import '../utils/update_dialog.dart';
import '../utils/opened_file_launcher.dart';
import '../utils/video_player_navigation.dart';
import '../mixins/mounted_set_state_mixin.dart';
import '../mixins/refreshable.dart';
import '../widgets/overlay_sheet.dart';
import '../mixins/tab_visibility_aware.dart';
import 'big_p/big_p_mobile_host.dart';
import 'big_p/big_p_mobile_session.dart';
import 'main/mobile_main_scaffold.dart';
import 'main/mobile_tab_bar.dart';
import '../navigation/navigation_tabs.dart';
import '../navigation/profile_navigation_scope.dart';
import '../profiles/active_profile_binder.dart';
import '../profiles/active_profile_provider.dart';
import '../profiles/plex_home_service.dart';
import '../providers/download_provider.dart';
import '../providers/multi_server_provider.dart';
import '../providers/seerr_provider.dart';
import '../providers/hidden_libraries_provider.dart';
import '../providers/libraries_provider.dart';
import '../providers/playback_state_provider.dart';
import '../widgets/settings_builder.dart';
import '../widgets/tv/tv_account_menu.dart';
import '../widgets/tv/tv_reconnect_item.dart' show tvReconnectFocusKey;
import '../widgets/tv/tv_top_navigation.dart' show tvNavProfileFocusKey;
import '../widgets/tv_virtual_keyboard.dart';
import '../services/api_cache.dart';
import '../services/multi_server_manager.dart';
import '../services/offline_watch_sync_service.dart';
import '../services/settings_service.dart';
import '../services/speech_search_service.dart';
import '../providers/offline_mode_provider.dart';
import '../services/companion_remote/companion_host_keeper.dart';
import '../services/companion_remote/companion_remote_host_controller.dart';
import '../services/companion_remote/companion_remote_receiver.dart';
import '../services/companion_remote/playback_handoff.dart';
import '../services/companion_remote/playback_handoff_profile_switch.dart';
import '../services/companion_remote/playback_handoff_receiver.dart';
import '../services/companion_remote/pleya_fly_follow.dart';
import '../services/companion_remote/pleya_fly_receive.dart';
import '../widgets/pleya_fly/fly_follow_indicators.dart';
import '../services/fullscreen_state_manager.dart';
import '../providers/companion_remote_provider.dart';
import '../models/companion_remote/remote_command.dart';
import '../utils/desktop_window_padding.dart';
import '../widgets/side_navigation_rail.dart';
import '../focus/dpad_navigator.dart';
import '../focus/key_event_utils.dart';
import 'home/mobile_landing_screen.dart';
import 'discover_screen.dart';
import 'libraries/library_quick_picker_sheet.dart';
import 'libraries/libraries_screen.dart';
import 'libraries/mobile_libraries_screen.dart';
import 'tv/sections/tv_libraries_screen.dart';
import 'tv/sections/tv_personal_media_overview_screens.dart';
import 'main/scroll_tab_to_top.dart';
import 'livetv/live_tv_screen.dart';
import 'search_screen.dart';
import 'seerr/seerr_discover_screen.dart';
import 'downloads/downloads_screen.dart';
import 'settings/settings_screen.dart';
import 'profile/profile_switch_screen.dart';
import 'tv/tv_movies_landing_screen.dart';
import 'tv/tv_offline_home_screen.dart';
import 'tv/tv_series_landing_screen.dart';
import '../services/opened_file_service.dart';
import '../services/system_shelf_service.dart';
import '../watch_together/watch_together.dart';

export '../navigation/main_screen_scope.dart'
    show MainScreenFocusScope, MainScreenScopeAspect, SideNavigationBleedBuilder;

/// Provides access to the main screen's focus control.
// MainScreenFocusScope and SideNavigationBleedBuilder live in
// navigation/main_screen_scope.dart (re-exported above) so widgets like the
// browse rail can import the scope without an import cycle through this file.

@visibleForTesting
({double left, double width}) mainScreenSideNavigationContentLayout({
  required double viewportWidth,
  required double currentSideNavigationWidth,
  required double reservedSideNavigationWidth,
}) {
  return (
    left: currentSideNavigationWidth,
    width: (viewportWidth - reservedSideNavigationWidth).clamp(0.0, double.infinity).toDouble(),
  );
}

@visibleForTesting
bool shouldRetryActiveProfileBindAfterReconnect({
  required bool hasActiveProfile,
  required bool hasVisibleConnectedServers,
  required bool hasManagerOnlineServers,
  required bool hasKnownOfflineServers,
}) {
  return hasActiveProfile && !hasVisibleConnectedServers && (hasManagerOnlineServers || !hasKnownOfflineServers);
}

@visibleForTesting
bool shouldRenderMainScreenOffline({
  required bool providerOffline,
  required bool startupOfflineUntilConnected,
  required bool hasVisibleConnectedServers,
}) {
  return providerOffline || (startupOfflineUntilConnected && !hasVisibleConnectedServers);
}

/// OFF-1 follow-up: whether the TV top nav's focus needs recovering after an
/// offline→online transition. True only when the remote was left on the
/// reconnect pill right as it disappeared from the bar.
@visibleForTesting
bool shouldRecoverTvTopNavFocusAfterReconnect({required bool reconnectItemWasFocused, required bool isOfflineNow}) {
  return reconnectItemWasFocused && !isOfflineNow;
}

/// Destinations with no bar slot of their own, and where that slot went.
///
/// `phoneOnly: false` — every mobile shell drops it in favour of Mijn Pleya,
/// still built by [_MainScreenState._buildScreens] and still reachable there.
/// Downloads is the exception offline: with Home, Series, Films, Bibliotheken,
/// Live TV, Zoeken and Aanvragen all gone there is room for it, and it is what
/// the user came for.
///
/// `phoneOnly: true` — only the **phone's** bar drops it, to make room for
/// Series and Films; the iPad keeps its own slot (DEC-103: fase 2 is an
/// iPhone phase, and dropping these on the iPad too would cost it two slots
/// and hand it nothing back):
/// - Bibliotheken: a row in Mijn Pleya, together with the library quick picker
///   that used to hang off this slot's long-press (DEC-104).
/// - Zoeken: the search icon in the mobile page header. It stays a tab, so
///   there is exactly one `SearchScreen` in the tree; `mainScreenSelectedBarTab`
///   decides which slot lights up while it is on screen.
const _tabsWithoutBarSlot = <NavigationTabId, ({bool phoneOnly})>{
  NavigationTabId.watchlist: (phoneOnly: false),
  NavigationTabId.downloads: (phoneOnly: false),
  NavigationTabId.requests: (phoneOnly: false),
  NavigationTabId.settings: (phoneOnly: false),
  NavigationTabId.libraries: (phoneOnly: true),
  NavigationTabId.search: (phoneOnly: true),
};

/// The bottom bar's own order on a phone: Home · Series · Films · Live TV ·
/// Mijn Pleya, as `01-series-landing.png` and `05-zoeken.png` show it.
///
/// [allNavigationTabs] puts Films before Series because that is the order the
/// Unified TV mockups use, and that list is under a TV authority. Reordering it
/// there would move the TV rail; reordering here moves only the phone's bar.
///
/// Safe because the bar never works on index: `onDestinationSelected` calls
/// `_selectTab(tabs[i].id)` and `selectedIndex` comes from an `indexWhere` on
/// the tab id, so the bar's order is free to differ from the screens list.
const _phoneBarOrder = [NavigationTabId.discover, NavigationTabId.series, NavigationTabId.movies];

@visibleForTesting
List<NavigationTab> mainScreenBottomNavigationTabs({
  required List<NavigationTab> visibleTabs,
  required bool isMobile,
  required bool isOffline,
  required NavigationTabId currentTab,
  bool isPhone = false,
}) {
  if (!isMobile) return visibleTabs;
  final slots = visibleTabs.where((tab) {
    final rule = _tabsWithoutBarSlot[tab.id];
    if (rule == null) return true;
    if (rule.phoneOnly) return !isPhone;
    return isOffline && tab.id == NavigationTabId.downloads;
  }).toList();
  if (!isPhone) return slots;
  // Leading slots first in the order above, then everything else in the order
  // [allNavigationTabs] gave it. Written as two passes rather than a sort so
  // the tail's relative order is preserved by construction: a comparator that
  // calls every unranked tab equal only keeps them in place if the sort is
  // stable, and `List.sort` is not.
  return [
    for (final id in _phoneBarOrder) ...slots.where((tab) => tab.id == id),
    ...slots.where((tab) => !_phoneBarOrder.contains(tab.id)),
  ];
}

/// [tab]'s own bar slot when it still has one, and [whenAbsent] when it does
/// not. The phone's bar has no Bibliotheken and no Zoeken since fase 2; the
/// iPad's still has both.
NavigationTabId _ownSlotOr(NavigationTabId tab, List<NavigationTabId> barTabs, NavigationTabId whenAbsent) =>
    barTabs.contains(tab) ? tab : whenAbsent;

/// Which bottom-bar destination should light up for [currentTab].
///
/// Tapping Downloads inside My Pleya makes Downloads the current tab, but on
/// mobile online Downloads has no slot in the bar. Without this projection the
/// bar's `indexWhere` returns -1, falls back to 0, and Home lights up while
/// the user is looking at their downloads.
///
/// [barTabs] is what the bar actually renders, so the answer is checked
/// against reality rather than against an assumption about which destinations
/// exist. A tab can be current while its natural target is absent: Live TV
/// without a tuner, or an online-only tab in the frame before
/// `_normalizeTabForMode` has moved the selection. In those cases the first
/// bar destination is the honest fallback, and it is the same thing the bar
/// would have shown anyway, only now deliberately.
@visibleForTesting
NavigationTabId mainScreenSelectedBarTab({
  required NavigationTabId currentTab,
  required bool isOffline,
  required List<NavigationTabId> barTabs,
  NavigationTabId? searchOrigin,
}) {
  final preferred = switch (currentTab) {
    // Films and Series are TV-only and never appear in a bottom bar, so they
    // can only be `currentTab` here on a device that has no bar at all. They
    // still need a case: the mapping is exhaustive by design, and the answer
    // for a browse destination offline is Downloads, same as its neighbours.
    NavigationTabId.discover ||
    NavigationTabId.movies ||
    NavigationTabId.series ||
    NavigationTabId.liveTv => isOffline && !barTabs.contains(currentTab) ? NavigationTabId.downloads : currentTab,
    // Offline the bar is Downloads plus My Pleya, so Downloads points at
    // itself; online it lives behind My Pleya.
    NavigationTabId.downloads => isOffline ? NavigationTabId.downloads : NavigationTabId.myPleya,
    // Bibliotheken and Zoeken are the two fase-2 movers, and both ask the bar
    // rather than assume: on the phone they have no slot and light the surface
    // that now holds their entry point, on the iPad they still have their own
    // and light that.
    //
    // Named here rather than left to the `barTabs.first` fallback at the bottom
    // of this function. That fallback lights Home, which is exactly the bug
    // this projection exists to prevent, one destination further along.
    //
    // Bibliotheken became a row in Mijn Pleya, so Mijn Pleya lights up.
    NavigationTabId.libraries =>
      isOffline ? NavigationTabId.downloads : _ownSlotOr(NavigationTabId.libraries, barTabs, NavigationTabId.myPleya),
    // Zoeken is entered from the search icon on whichever tab the user was
    // already on, so the bar keeps lighting that tab rather than always
    // reverting to Home — `05-zoeken.png` only proves the Home case, since
    // that is the surface it was shot from. `searchOrigin` is `null` only
    // when the app never recorded a switch into Zoeken (a cold `search`
    // startup tab, restored session state); `discover` is the same fallback
    // the Home case already produces.
    NavigationTabId.search =>
      isOffline
          ? _ownSlotOr(
              NavigationTabId.search,
              barTabs,
              searchOrigin != null && barTabs.contains(searchOrigin) ? searchOrigin : NavigationTabId.downloads,
            )
          : _ownSlotOr(NavigationTabId.search, barTabs, searchOrigin ?? NavigationTabId.discover),
    NavigationTabId.watchlist ||
    NavigationTabId.requests ||
    NavigationTabId.settings ||
    NavigationTabId.myPleya => NavigationTabId.myPleya,
  };

  if (barTabs.contains(preferred)) return preferred;
  return barTabs.isEmpty ? currentTab : barTabs.first;
}

@visibleForTesting
bool shouldPassTvosMenuToSystem({
  required bool isAppleTV,
  required bool isShowingProfileSelection,
  required bool isOverlaySheetOpen,
  required bool isRouteCurrent,
  required bool isSidebarFocused,
  required bool hasVisibleTabs,
  required bool isCurrentTabRoot,
}) {
  return isAppleTV &&
      isSidebarFocused &&
      !isShowingProfileSelection &&
      !isOverlaySheetOpen &&
      isRouteCurrent &&
      hasVisibleTabs &&
      isCurrentTabRoot;
}

/// Which visible tab `onTabNext`/`onTabPrevious` (companion remote) should
/// move to from [currentTab], wrapping around the ends of [visibleTabs].
/// Returns `null` when [currentTab] isn't among [visibleTabs] — the caller
/// then leaves the selection untouched, matching the original inline
/// `idx >= 0` guard.
@visibleForTesting
NavigationTabId? mainScreenAdjacentTabId({
  required List<NavigationTab> visibleTabs,
  required NavigationTabId currentTab,
  required bool forward,
}) {
  final idx = visibleTabs.indexWhere((t) => t.id == currentTab);
  if (idx < 0) return null;
  final nextIdx = forward ? (idx + 1) % visibleTabs.length : (idx - 1 + visibleTabs.length) % visibleTabs.length;
  return visibleTabs[nextIdx].id;
}

@visibleForTesting
enum ProfileInvalidationAction { none, waitForProfileSwitch, invalidateNow }

@visibleForTesting
ProfileInvalidationAction profileInvalidationAction({
  required String? previousProfileId,
  required String? currentProfileId,
  required bool wasBindingPreviously,
  required bool isBindingNow,
  required bool hasPendingProfileSwitchInvalidation,
  required String? pendingProfileSwitchInvalidationId,
}) {
  if (currentProfileId != previousProfileId) {
    return ProfileInvalidationAction.waitForProfileSwitch;
  }
  if (hasPendingProfileSwitchInvalidation && pendingProfileSwitchInvalidationId == currentProfileId) {
    return ProfileInvalidationAction.none;
  }
  if (wasBindingPreviously && !isBindingNow) {
    return ProfileInvalidationAction.invalidateNow;
  }
  return ProfileInvalidationAction.none;
}

/// The distinct outcomes of a Menu/back press on the main shell, decided
/// purely from the caller's already-computed inputs — see `_handleMainBack`,
/// which reads `_lastBackPressAt`/context to build those inputs and then
/// performs the side effect (navigate home, exit, arm the snackbar, or the
/// tvOS no-op) that matches the outcome below.
@visibleForTesting
enum MainBackDecision {
  /// No tabs are visible at all (e.g. mid-teardown) — swallow the press.
  noVisibleTabs,

  /// Not on the home tab yet — Back/Menu navigates there first.
  goHome,

  /// On tvOS, already on the home tab: the engine normally passes root Menu
  /// presses through to UIKit, so a stale event reaching here should not
  /// show an exit prompt that cannot be honored app-side.
  tvMenuPassthroughStale,

  /// On the home tab, a second press landed within the exit window — exit.
  exitNow,

  /// On the home tab, first press (or the window lapsed) — arm the
  /// "press back again to exit" prompt.
  armExitPrompt,
}

/// What a Back/Menu press does on the fase-7 TV root, before the shared
/// [mainBackKeyDecision] gets a say.
///
/// Hoofdstuk 7.5 is an ordered list, and the order is the whole contract: a
/// nested Mijn Pleya route or a complete catalog closes first, *then* content
/// hands the focus to the top navigation, and only a press that finds neither
/// reaches the root. Written as a pure function because the order is what
/// breaks, and it breaks silently — a shell that checked the focus first would
/// send someone standing in Bibliotheken to the bar instead of back to the hub,
/// and nothing would throw.
@visibleForTesting
enum TvBackStep {
  /// Step 2: something is open inside the active destination. Close it.
  popNested,

  /// Step 4: root content holds the focus. Move it to the top navigation.
  focusTopNavigation,

  /// Step 5: the top navigation holds the focus at the root. Hand over to the
  /// shared decision, which is where the tvOS system contract lives.
  rootContract,
}

@visibleForTesting
TvBackStep tvBackStep({required bool hasNestedRoute, required bool isNavigationFocused}) {
  // Deliberately ahead of the focus test: Back inside a nested route means
  // "leave this route" whether the remote is still on a card or has already
  // walked up to the bar.
  if (hasNestedRoute) return TvBackStep.popNested;
  return isNavigationFocused ? TvBackStep.rootContract : TvBackStep.focusTopNavigation;
}

@visibleForTesting
MainBackDecision mainBackKeyDecision({
  required bool hasVisibleTabs,
  required bool isAtHomeTab,
  required bool isAppleTV,
  required bool hasRecentBackPress,
}) {
  if (!hasVisibleTabs) return MainBackDecision.noVisibleTabs;
  if (!isAtHomeTab) return MainBackDecision.goHome;
  if (isAppleTV) return MainBackDecision.tvMenuPassthroughStale;
  if (hasRecentBackPress) return MainBackDecision.exitNow;
  return MainBackDecision.armExitPrompt;
}

/// The destination stack every shell hosts: one child painted, the rest laid
/// out behind it, and — the part that is not free — none of the rest reachable.
///
/// `IndexedStack` keeps its offscreen children mounted, which is the whole
/// reason it is used: a destination switch must not cost a rebuild of a
/// provider graph, a scroll position or a set of focus nodes (hoofdstuk 24).
/// What it does *not* do is take them out of the focus tree. `TickerMode`
/// silences their animations and nothing silenced their focusables, so the app
/// held a complete second copy of every destination — its cards, its chips, its
/// retry buttons — all focusable, all invisible, in the same scope as the one on
/// screen. A programmatic focus or one traversal step could land on any of them,
/// and the remote then moved something nobody could see (P5). Eleven other
/// places in this repo already pair the two; this was the one that did not.
///
/// Top-level and `@visibleForTesting` so the guard can be driven as the
/// production composition rather than as a copy of it — the same reason
/// [mainScreenSideNavigationContentLayout] is.
@visibleForTesting
Widget mainScreenDestinationStack({required List<Widget> screens, required int currentIndex, GlobalKey? stackKey}) {
  return IndexedStack(
    key: stackKey,
    index: currentIndex,
    clipBehavior: Clip.none,
    children: [
      for (var i = 0; i < screens.length; i++)
        ExcludeFocus(
          excluding: i != currentIndex,
          child: TickerMode(enabled: i == currentIndex, child: screens[i]),
        ),
    ],
  );
}

class MainScreen extends StatefulWidget {
  final bool isOfflineMode;

  /// When `true`, the previous screen (typically [SetupScreen]) already
  /// resolved the launch profile prompt — skip the postFrame prompt that
  /// would otherwise re-fire it.
  final bool initialPromptHandled;

  const MainScreen({super.key, this.isOfflineMode = false, this.initialPromptHandled = false});

  /// Test-only: whether a resume asks for a profile, which otherwise depends
  /// on the platform.
  @visibleForTesting
  static bool? debugAskProfileOnResume;

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen>
    with RouteAware, WindowListener, WidgetsBindingObserver, MountedSetStateMixin {
  NavigationTabId _currentTab = NavigationTabId.discover;
  String? _selectedLibraryGlobalKey;

  /// Whether the app is in offline mode (no server connection)
  bool _isOffline = false;

  /// Computed index — searches the same _getVisibleTabs() that _buildScreens iterates,
  /// so _screens[_currentIndex] is always the widget for _currentTab.
  int get _currentIndex {
    final tabs = _getVisibleTabs(_isOffline);
    final idx = tabs.indexWhere((t) => t.id == _currentTab);
    return (idx >= 0 ? idx : 0).clamp(0, _screens.length - 1);
  }

  /// Last selected online tab (restored when coming back online after an offline fallback)
  NavigationTabId? _lastOnlineTabId;

  /// A preferred startup section (e.g. Live TV) that wasn't visible yet at cold
  /// start because servers bind asynchronously. Applied once it becomes
  /// available (see [_handleLiveTvChanged]); cleared on any explicit selection.
  NavigationTabId? _pendingStartupTab;

  /// The tab that was active right before switching into Zoeken, so the bar
  /// can return to it rather than always assuming Home (`mainScreenSelectedBarTab`).
  /// Stale once Zoeken is no longer current, but never read in that state.
  NavigationTabId? _searchOpenedFromTab;

  /// Whether we auto-switched to Downloads because the previous tab was unavailable offline
  bool _autoSwitchedToDownloads = false;

  OfflineModeProvider? _offlineModeProvider;
  LocalLibraryProvider? _localLibraryProvider;
  bool _hasLocalLibrary = false;

  void _handleLocalLibraryChanged() {
    if (!mounted) return;
    final available = _localLibraryProvider?.hasContent ?? false;
    if (available == _hasLocalLibrary) return;
    final previous = _currentTab;
    setState(() {
      _hasLocalLibrary = available;
      _screens = _buildScreens(_isOffline);
      _currentTab = _normalizeTabForMode(previous, _isOffline);
    });
  }

  MultiServerProvider? _multiServerProvider;
  SeerrProvider? _seerrProvider;
  WatchlistProvider? _watchlistProvider;
  RouteObserver<PageRoute<dynamic>>? _profileRouteObserver;
  bool _lastHasLiveTv = false;
  bool _lastHasSeerr = false;
  bool _lastHasWatchlist = false;

  /// Whether a reconnection attempt is in progress
  bool _isReconnecting = false;

  /// Startup routed here explicitly offline. Keep the offline shell until a
  /// visible server actually connects; provider warmup can be optimistic when
  /// failed Plex servers have no live client yet.
  bool _offlineUntilConnected = false;

  /// Prevents double-pushing the profile selection screen
  bool _isShowingProfileSelection = false;
  Map<String, dynamic>? _pendingAndroidUpdate;

  late List<Widget> _screens;
  final GlobalKey<State<DiscoverScreen>> _discoverKey = GlobalKey();
  // Plain keys: `TvMoviesLandingScreen`/`TvSeriesLandingScreen` and the two
  // fase-2 `MobileLandingScreen` landings are all stateless wrappers over the
  // shared catalog screen, so there is no state to reach into — the key only
  // keeps each page's element identity stable across a tab switch, and lets
  // `_screenKeyFor` answer for every destination instead of returning null for
  // two of them, which is what silently skipped onTabShown/onTabHidden.
  final GlobalKey _moviesKey = GlobalKey();
  final GlobalKey _seriesKey = GlobalKey();
  final GlobalKey<State<LibrariesScreen>> _librariesKey = GlobalKey();

  /// The phone's Bibliotheken picker. Its own key beside [_librariesKey]: the
  /// phone never mounts the shared `LibrariesScreen` as a tab, so that key has
  /// no state there and a library chosen in the quick picker was dropped
  /// (issue #112).
  final GlobalKey<State<MobileLibrariesScreen>> _mobileLibrariesKey = GlobalKey();
  final GlobalKey<State<LiveTvScreen>> _liveTvKey = GlobalKey();
  final GlobalKey<State<SearchScreen>> _searchKey = GlobalKey();
  final GlobalKey<State<DownloadsScreen>> _downloadsKey = GlobalKey();
  final GlobalKey<State<SettingsScreen>> _settingsKey = GlobalKey();
  final GlobalKey<State<WatchlistScreen>> _watchlistKey = GlobalKey();
  final GlobalKey _myPleyaKey = GlobalKey();
  final GlobalKey<SideNavigationRailState> _sideNavKey = GlobalKey();
  final GlobalKey _destinationStackKey = GlobalKey();

  /// Fase 7's TV root. Created once and never rebuilt away, for the same reason
  /// [_focus] is: it holds the active destination and the per-destination focus
  /// memory, and a shell that recreated it would forget where the viewer was
  /// every time a server came online.
  final TvNavigationCoordinator _tvNav = TvNavigationCoordinator();

  /// The one thing on this shell allowed to say "the remote belongs in the
  /// content now" (P2). See [TvContentFocusAuthority] for the three paths this
  /// replaces and the contract it keeps.
  final TvContentFocusAuthority _tvContentFocus = TvContentFocusAuthority();

  /// Coalesces the page switches of a sweep over the bar (DEC-194).
  late final TvRingSettle _tvRingSettle = TvRingSettle(activate: _activateTvRingDestination);

  /// Android TV's way up into the bar while it is in flight: the pill it is
  /// heading for and the focus request that owns it (see [_focusSidebar]).
  ({TvDestinationId target, int intent})? _tvBarEntry;

  /// The bar's focus nodes. Owned here rather than by [TvTopNavigation] so a
  /// rebuild of the bar cannot dispose the node the remote is standing on —
  /// the same ownership rule the rail follows.
  final FocusMemoryTracker _tvNavNodes = FocusMemoryTracker(debugLabelPrefix: 'tvNav');

  final GlobalKey<TvMyPleyaScreenState> _tvMyPleyaKey = GlobalKey();

  /// Reaches the `WatchlistScreen` inside Mijn Pleya ▸ Kijklijst.
  ///
  /// A *second* key beside [_watchlistKey], not a reuse of it, for the same
  /// reason [_tvLibrariesKey] is: the screens list still builds its own
  /// `WatchlistScreen` behind the `IndexedStack`, and one `GlobalKey` cannot be
  /// on two mounted widgets. The offstage one is the copy `ExcludeFocus` in
  /// [_buildTickerAwareStack] now keeps out of the focus tree (P5).
  final GlobalKey<State<WatchlistScreen>> _tvWatchlistKey = GlobalKey();

  /// Reaches the `TvLibrariesScreen` inside Mijn Pleya ▸ Bibliotheken, so the
  /// hoofdstuk 6.4 adapter can call the same `loadLibraryByKey` the rail's
  /// library rows have always called. Not `LibrariesScreen` — DEC-092 (LIB7)
  /// gave TV its own bronbeheer screen; the shared class still backs
  /// [_librariesKey] above for desktop and mobile.
  final GlobalKey<State<TvLibrariesScreen>> _tvLibrariesKey = GlobalKey();
  final GlobalKey<State<TvCollectionsOverviewScreen>> _tvCollectionsKey = GlobalKey();
  final GlobalKey<State<TvPlaylistsOverviewScreen>> _tvPlaylistsKey = GlobalKey();

  /// The remembered Live TV capability for this profile. See
  /// [TvLiveTvCapabilityStore] for why a poll may not clear it.
  bool _tvLiveTvRemembered = false;

  /// Whether this session draws the fase-7 TV shell. A single predicate rather
  /// than scattered `isTV()` calls, so the shell, the focus chain, the back
  /// chain and the screens list cannot end up disagreeing about which root is
  /// on screen.
  bool get _isTvShell => PlatformDetector.isTV();

  TvMyPleyaScreenState? get _tvMyPleya => _tvMyPleyaKey.currentState;

  // Focus management for sidebar/content switching
  final SidebarFocusCoordinator _focus = SidebarFocusCoordinator();

  FocusScopeNode get _sidebarFocusScope => _focus.sidebarScope;
  FocusScopeNode get _contentFocusScope => _focus.contentScope;
  bool get _isSidebarFocused => _focus.isSidebarFocused;
  bool _isSidebarInteractionExpanded = false;
  bool _isOverlaySheetOpen = false;

  /// The binder is now owned by a top-level [Provider] (see main.dart) so
  /// the splash can await its first settle before navigating here. We just
  /// observe its [ActiveProfileProvider.isBinding] state for the once-only
  /// priming below.
  PlexHomeService? _plexHomeService;
  ActiveProfileProvider? _activeProfileForListener;
  String? _lastSeenProfileId;
  // Tracks ActiveProfileProvider.isBinding from the previous notification
  // so we can detect a binding-just-settled transition for the *same*
  // active profile id (e.g. after a borrow/remove rebind). Without this
  // we only invalidate on id change and the libraries sidebar keeps
  // stale entries until the user switches profiles.
  bool _wasBindingPrev = false;
  bool _hasPendingProfileSwitchInvalidation = false;
  String? _pendingProfileSwitchInvalidationId;

  /// Subscription to MultiServerManager status changes. Starts the waiting
  /// downloads as soon as a server comes online, also one that comes later than
  /// the first or comes back.
  StreamSubscription<Map<String, bool>>? _serverStatusSub;

  /// The servers that are online, each with the moment it may start the waiting
  /// downloads. That is a little later, so one that comes and goes does not
  /// start them each time.
  final Map<String, Timer> _downloadServers = {};
  static const _downloadServerSettle = Duration(seconds: 3);

  /// Listener that fires when [ActiveProfileBinder] settles (Plex *and*
  /// Jellyfin both bound). Drives the once-per-launch priming of
  /// LibrariesProvider + watch sync + tab fullRefresh — wiring this off
  /// the first online-server emission instead would prime before
  /// Jellyfin gets added, leaving its libraries out of the navbar.
  VoidCallback? _bindingSettleListener;
  bool _startupServicesPrimed = false;
  Timer? _startupSettleTimeout;

  /// Hard ceiling on how long we wait for [ActiveProfileBinder] to settle
  /// before priming the UI anyway. The binder always calls
  /// `markBindingFinished` in its `finally`, but this is a defence in depth:
  /// if a transient bug or hung HTTP path keeps `isBinding` true, the user
  /// would otherwise see an empty Discover screen forever. After the
  /// fallback fires the screens render their normal "no servers" state and
  /// the user can pull-to-refresh / open settings.
  static const _startupSettleFallback = Duration(seconds: 15);
  static const _backExitWindow = Duration(seconds: 3);
  DateTime? _lastBackPressAt;

  StreamSubscription<String>? _externalSearchSubscription;

  @override
  void initState() {
    super.initState();
    _isOffline = widget.isOfflineMode;
    _offlineUntilConnected = widget.isOfflineMode;

    WidgetsBinding.instance.addObserver(this);
    ProfileSwitchScreen.gateOpen.addListener(_onProfileGateChanged);
    _focus.addListener(_handleSidebarFocusChanged);
    _listenForExternalSearchQueries();

    if (PlatformDetector.isDesktopOS()) {
      windowManager.addListener(this);
      windowManager.setPreventClose(true);
    }

    // Synchronize _lastHasLiveTv with provider before building screens
    // so _buildScreens and _hasLiveTv getter agree from the start.
    try {
      _lastHasLiveTv = context.read<MultiServerProvider>().hasLiveTv;
    } catch (_) {
      _lastHasLiveTv = false;
    }
    try {
      _lastHasSeerr = context.read<SeerrProvider>().isConfigured;
    } catch (_) {
      _lastHasSeerr = false;
    }
    try {
      _lastHasWatchlist = context.read<WatchlistProvider>().hasWatchlist;
    } catch (_) {
      _lastHasWatchlist = false;
    }
    _currentTab = _defaultTabForMode(_isOffline);
    // Fase 7: seed the bar before the first frame, then load the remembered
    // Live TV capability. Reading it is async, so the bar opens on what the
    // live poll knows and gains the remembered slot a moment later — the one
    // direction that cannot hide a destination someone was aiming at.
    if (_isTvShell) {
      // PB-1: the approved detail, collection, person and settings surfaces keep
      // the top bar, so the pushes that used to go full-window over the shell
      // come here instead. Registered only on TV, so every other platform keeps
      // the profile navigator untouched.
      tvContentRouteRegistry.attach(_pushTvContentRoute);
      _tvNav.syncToTab(_currentTab);
      _syncTvDestinations();
      unawaited(_loadTvLiveTvCapability());
      // A cold start lands on the bar, with the startup destination lit — the
      // same place a destination switch leaves the remote (P2).
      //
      // There was no initial focus request on TV at all before this. The remote
      // ended up wherever `DiscoverScreen`'s initial-load post-frame put it,
      // and that path is now allowed to move focus only against an armed
      // intent — so without this the first frame would have no primary focus,
      // which on tvOS is not "nothing highlighted" but "the D-pad does
      // nothing": the engine claims every press before UIKit sees it (see
      // CLAUDE.md's engine-swizzle gotcha), and a tree with no focused node
      // swallows them.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focusSidebar();
      });
    }
    _lastOnlineTabId = _isOffline ? null : NavigationTabId.discover;
    _autoSwitchedToDownloads = _isOffline && _currentTab == NavigationTabId.downloads;
    // If the preferred startup section isn't visible yet (e.g. Live TV before
    // servers finish binding), remember it and switch once it becomes available.
    final preferredStartup = SettingsService.instanceOrNull?.read(SettingsService.startupSection);
    _pendingStartupTab = (!_isOffline && preferredStartup != null && preferredStartup != _currentTab)
        ? preferredStartup
        : null;
    _screens = _buildScreens(_isOffline);

    if (kPleyaVerify) {
      AutomationNavigationHooks.instance.registerSelectTab(_selectTab);
    }

    // Warm the TV keyboard's text-layout caches off the first real open
    // (measured ~315ms first-open frame on low-end boxes, mostly cold font
    // shaping). Delayed past the startup burst; no-op off TV.
    if (PlatformDetector.isTV()) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Future.delayed(const Duration(seconds: 3), () {
          if (mounted) warmUpTvVirtualKeyboardText(context);
        });
      });
    }

    // Set up Watch Together callbacks immediately (must be synchronous to catch early messages)
    if (!_isOffline) {
      _setupWatchTogetherCallback();
      _setupSystemShelfDeepLink();
    }
    // Outside the online check: a file on this device plays without a server.
    _setupOpenedFiles();

    // Wire profile binder + tracker bootstrap (skip in offline mode)
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;

      final activeProfile = context.read<ActiveProfileProvider>();
      _activeProfileForListener = activeProfile;
      _lastSeenProfileId = activeProfile.activeId;
      // Vals alarm: hij wordt verwijderd via _activeProfileForListener in dispose.
      // ignore: always-remove-listener
      activeProfile.addListener(_onActiveProfileChanged);
      _plexHomeService = context.read<PlexHomeService>();
      unawaited(_plexHomeService!.start());
      final manager = context.read<MultiServerProvider>().serverManager;
      // Read the binder so the Provider's `lazy: false` create has fired
      // for sure; start only in online mode so explicit startup offline does
      // not immediately kick off the same connection attempts it skipped.
      final binder = context.read<ActiveProfileBinder>();
      if (!_isOffline) binder.start();
      _runStartupOnFirstOnlineServer(manager);

      if (!_isOffline) {
        // Settings-only initialization — profile identity is managed by
        // ActiveProfileProvider + ActiveProfileBinder.
        final userProfileProvider = context.userProfile;
        await userProfileProvider.initialize();
        if (!mounted) return;

        // Ensure first login (or any unset profile state) requires explicit selection.
        await _promptForInitialProfileSelection();
        if (!mounted) return;

        // Auto-start companion remote server once the active profile is known.
        if (_companionRemoteSetup) {
          unawaited(_autoStartCompanionRemoteServer());
        }
      } else if (_companionRemoteSetup) {
        // Started offline: nothing is wanted yet, but the keeper must exist so
        // its watchdog starts the host once the app is online.
        unawaited(_autoStartCompanionRemoteServer());
      }

      // Focus content initially (replaces autofocus which caused focus stealing issues)
      // Skip if profile selection is on top — it manages its own focus.
      if (!_isSidebarFocused && !_isBehindProfileChoice) {
        _contentFocusScope.requestFocus();
      }

      _updateTvosMenuPassthrough();

      // Check for updates on startup
      unawaited(_checkForUpdatesOnStartup());
    });
  }

  /// Run startup tasks that depend on having at least one online server:
  /// initialize and load the libraries provider, kick off the initial
  /// watch-state sync, and (for Plex) resume any queued downloads. The
  /// legacy [SetupScreen] path used to do all this before navigating to
  /// MainScreen; with the binder taking over for the connect, we hook
  /// into [ActiveProfileProvider.isBinding] (for the once-only priming,
  /// which must wait for *all* connections — Plex *and* Jellyfin — to
  /// land so the navbar shows libraries from both backends) and
  /// [MultiServerManager.statusStream] (for download resume, which cares about
  /// each server that comes online).
  void _runStartupOnFirstOnlineServer(MultiServerManager manager) {
    if (_isOffline) return;

    final activeProfile = context.read<ActiveProfileProvider>();

    void primeServicesOnBindingSettle({bool fromTimeout = false}) {
      if (_startupServicesPrimed || !mounted) return;
      // Wait for the binder to finish — `_rebind` only flips `isBinding`
      // false after both `_bindPlexHome` AND `_bindJoinRows` (where
      // Jellyfin gets added) complete. Priming on the first Plex status
      // emit instead would load libraries before Jellyfin is registered.
      //
      // The `fromTimeout` escape hatch lets the [_startupSettleTimeout]
      // bypass this gate if the binder has somehow not flipped the flag
      // within [_startupSettleFallback]. Logs a warning so the silent
      // path is still surfaced in diagnostics.
      if (activeProfile.isBinding && !fromTimeout) return;
      if (fromTimeout) {
        appLogger.w(
          'ActiveProfileBinder still binding after ${_startupSettleFallback.inSeconds}s '
          '— priming UI anyway so the user is not stuck on an empty screen.',
        );
        // This session can have opened after the bind began and so never saw it
        // start. Its end still has to load what this pass is too early for.
        _wasBindingPrev = activeProfile.isBinding;
      }
      // Set the guard before the await so re-entrant listener fires can't
      // race a second prime.
      _startupServicesPrimed = true;
      _startupSettleTimeout?.cancel();
      _startupSettleTimeout = null;

      unawaited(_primeOnlineServices(manager));
    }

    // Listen for binding-settle so the once-only priming runs after both
    // Plex and Jellyfin are wired up.
    _bindingSettleListener = () {
      primeServicesOnBindingSettle();
      if (!activeProfile.isBinding) _resumeDownloadsForNewServers(manager);
    };
    activeProfile.addListener(_bindingSettleListener!);

    // Defence in depth: bypass the binder gate after a hard ceiling so a
    // hung bind path can't strand the user on an empty screen.
    _startupSettleTimeout?.cancel();
    _startupSettleTimeout = Timer(_startupSettleFallback, () {
      primeServicesOnBindingSettle(fromTimeout: true);
    });

    // Fast paths: binder may have already settled / first Plex server may
    // already be online (binder finished before this microtask).
    primeServicesOnBindingSettle();
    _resumeDownloadsForNewServers(manager);
  }

  /// Shared online-entry hook for cold startup and reconnect-from-offline.
  /// It mirrors `_invalidateAllScreens`: libraries load before tab refreshes
  /// so screens don't initialize against an empty provider and remain blank.
  Future<void> _primeOnlineServices(MultiServerManager manager) async {
    if (manager.onlineServerIds.isNotEmpty) {
      if (!mounted) return;
      final mp = context.read<MultiServerProvider>();
      if (mp.hasConnectedServers) {
        final lp = context.read<LibrariesProvider>();
        lp.initialize(mp.aggregationService);
        await lp.loadLibraries();
        if (!mounted) return;
        context.read<OfflineWatchSyncService>().onServersConnected();
        unawaited(context.read<DownloadProvider>().refreshMetadataFromCache());
        _resumeDownloadsForNewServers(manager);
      }
    }

    if (!mounted) return;
    if (_discoverKey.currentState case final FullRefreshable refreshable) {
      refreshable.fullRefresh();
    }
    if (_librariesKey.currentState case final FullRefreshable refreshable) {
      refreshable.fullRefresh();
    }
    if (_searchKey.currentState case final FullRefreshable refreshable) {
      refreshable.fullRefresh();
    }
  }

  /// Starts the waiting downloads when a server has come online and stayed so:
  /// a queue started for the first server skips what is on another.
  ///
  /// During a profile switch the previous profile's servers are still online
  /// but hidden, and nothing on them may run.
  void _resumeDownloadsForNewServers(MultiServerManager manager) {
    if (!mounted) return;
    _serverStatusSub ??= manager.statusStream.listen((_) => _resumeDownloadsForNewServers(manager));
    final online = {
      if (!_isOffline)
        for (final MapEntry(:key, :value) in manager.onlineClients.entries)
          if (manager.isServerVisible(ServerId(key))) key: value,
    };
    for (final id in _downloadServers.keys.where((id) => !online.containsKey(id)).toList()) {
      final start = _downloadServers.remove(id);
      // Another server that came with it may still need this start.
      if (!_downloadServers.containsValue(start)) start?.cancel();
    }
    final added = online.keys.toSet().difference(_downloadServers.keys.toSet());
    if (added.isEmpty) return;
    late final Timer start;
    start = Timer(_downloadServerSettle, () {
      if (!mounted) return;
      // Hiding a server is not a change of its status, so it is looked at here.
      _downloadServers.removeWhere((id, other) => identical(other, start) && !manager.isServerVisible(ServerId(id)));
      final stayed = _downloadServers.keys.where((id) => identical(_downloadServers[id], start)).firstOrNull;
      final client = manager.onlineClients[stayed];
      if (client == null) return;
      final downloads = context.read<DownloadProvider>();
      unawaited(
        downloads.ensureInitialized().then((_) {
          if (mounted) downloads.resumeQueuedDownloads(client);
        }),
      );
    });
    for (final id in added) {
      _downloadServers[id] = start;
    }
  }

  void _onActiveProfileChanged() {
    final activeProfile = _activeProfileForListener;
    if (activeProfile == null) return;
    final id = activeProfile.activeId;
    final isBindingNow = activeProfile.isBinding;
    final action = profileInvalidationAction(
      previousProfileId: _lastSeenProfileId,
      currentProfileId: id,
      wasBindingPreviously: _wasBindingPrev,
      isBindingNow: isBindingNow,
      hasPendingProfileSwitchInvalidation: _hasPendingProfileSwitchInvalidation,
      pendingProfileSwitchInvalidationId: _pendingProfileSwitchInvalidationId,
    );

    if (action == ProfileInvalidationAction.waitForProfileSwitch) {
      _lastSeenProfileId = id;
      _wasBindingPrev = isBindingNow;
      _hasPendingProfileSwitchInvalidation = true;
      _pendingProfileSwitchInvalidationId = id;
      // We're called inside the synchronous notify cascade *before* the
      // binder's listener has fired (registration order). At this exact
      // instant `_isBinding` is still false, so calling awaitBindingSettle
      // here would resolve immediately. Hop to a microtask so the binder's
      // listener gets to flip the flag first, then wait properly.
      unawaited(
        Future.microtask(() async {
          final scheduledProfileId = id;
          if (!mounted) return;
          await activeProfile.awaitBindingSettle();
          if (!mounted) return;
          try {
            if (_hasPendingProfileSwitchInvalidation &&
                _pendingProfileSwitchInvalidationId == scheduledProfileId &&
                activeProfile.activeId == scheduledProfileId) {
              await _invalidateAllScreens();
            }
          } finally {
            if (_hasPendingProfileSwitchInvalidation && _pendingProfileSwitchInvalidationId == scheduledProfileId) {
              _hasPendingProfileSwitchInvalidation = false;
              _pendingProfileSwitchInvalidationId = null;
            }
          }
        }),
      );
      return;
    }

    // Same active id, but a rebind cycle for that profile just settled
    // (true → false transition). Fires after borrow / connection-removal
    // flows trigger ActiveProfileBinder.rebindIfActive, so the libraries
    // sidebar reflects the new server set without an app restart.
    if (action == ProfileInvalidationAction.invalidateNow) {
      _wasBindingPrev = isBindingNow;
      unawaited(_invalidateAllScreens(sameProfileRebind: true));
      return;
    }
    _wasBindingPrev = isBindingNow;
  }

  Future<void> _promptForInitialProfileSelection() async {
    if (!mounted || _isShowingProfileSelection) return;
    if (widget.initialPromptHandled) return;

    final activeProfile = context.read<ActiveProfileProvider>();
    // The provider's initialize() is fire-and-forget from MultiProvider —
    // wait for it to settle so `active` and `profiles` reflect storage
    // before we decide whether to prompt.
    await activeProfile.initialize();
    if (!mounted) return;

    final settingsService = await SettingsService.getInstance();
    if (!mounted) return;

    // Always prompt when there's no active profile but profiles exist
    // (fresh sign-in with multiple Plex Home users): otherwise the binder
    // has no profile to bind, and the user lands on an empty screen with
    // no way back to the picker.
    final hasNoActive = activeProfile.active == null && activeProfile.profiles.isNotEmpty;
    final requireOnOpen =
        settingsService.read(SettingsService.requireProfileSelectionOnOpen) && activeProfile.hasMultipleProfiles;

    if (!hasNoActive && !requireOnOpen) return;

    await _askForProfile();
  }

  /// Shows the chooser that has to be answered, unless one is already waiting
  /// (after deleting the active profile, for one).
  Future<void> _askForProfile() async {
    if (ProfileSwitchScreen.gateOpen.value) return;
    _isShowingProfileSelection = true;
    _setTvosMenuPassthrough(false);
    await Navigator.of(context, rootNavigator: true).push(ProfileSwitchScreen.gateRoute(offline: _isOffline));
    if (!mounted) return;
    _isShowingProfileSelection = false;
    _updateTvosMenuPassthrough();
    _offerPendingShelfLink();
  }

  /// The chooser came up or was answered, from here or from the profile pages.
  void _onProfileGateChanged() {
    if (!mounted) return;
    _updateTvosMenuPassthrough();
    if (ProfileSwitchScreen.gateOpen.value) return;
    _offerPendingShelfLink();
    // A session that started behind the chooser left the focus alone.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_isSidebarFocused && !_isBehindProfileChoice) _contentFocusScope.requestFocus();
    });
  }

  /// Whether a profile is being chosen, or may be about to: whatever was asked
  /// for from outside the app waits for the answer.
  bool get _isBehindProfileChoice => _isShowingProfileSelection || ProfileSwitchScreen.gateOpen.value;

  Future<void> _checkForUpdatesOnStartup() async {
    if (!mounted) return;

    final settingsService = await SettingsService.getInstance();
    if (!settingsService.read(SettingsService.autoCheckUpdatesOnStartup)) return;

    // Native updater (Sparkle/WinSparkle) handles everything — skip Flutter dialog
    if (UpdateService.useNativeUpdater) {
      await UpdateService.checkForUpdatesNative(inBackground: true);
      return;
    }

    try {
      final updateInfo = await UpdateService.checkForUpdatesOnStartup();

      if (updateInfo != null && updateInfo['hasUpdate'] == true && mounted) {
        if (AndroidUpdateCheck.isEnabled) {
          _pendingAndroidUpdate = updateInfo;
          _offerPendingAndroidUpdate();
          return;
        }
        await _showUpdateDialog(updateInfo);
      }
    } catch (e) {
      appLogger.e('Error checking for updates', error: e);
    }
  }

  /// Shows the waiting Android notice, but only with this screen in view: the
  /// answer can come in after a film has started. [didPopNext] tries again.
  void _offerPendingAndroidUpdate() {
    final updateInfo = _pendingAndroidUpdate;
    if (updateInfo == null || !mounted || _isShowingProfileSelection || _isOverlaySheetOpen) return;
    if (ModalRoute.of(context)?.isCurrent != true || isCoveredByOuterRoute(context)) return;
    _pendingAndroidUpdate = null;
    unawaited(_showUpdateDialog(updateInfo));
  }

  Future<void> _showUpdateDialog(Map<String, dynamic> updateInfo) => showUpdateAvailableDialog(
    context,
    updateInfo,
    title: t.update.available,
    dismissLabel: t.common.later,
    showSkipVersion: true,
  );

  /// Set up the Watch Together navigation callback for guests
  void _setupWatchTogetherCallback() {
    try {
      final watchTogether = context.read<WatchTogetherProvider>();
      watchTogether.onMediaSwitched = (ratingKey, serverId, mediaTitle) async {
        appLogger.d('WatchTogether: Media switch received - navigating to $mediaTitle');
        await _navigateToWatchTogetherMedia(ratingKey, serverId);
      };
      watchTogether.onHostExitedPlayer = () {
        appLogger.d('WatchTogether: Host exited player - exiting player for guest');
        // Meenemen: the Apple TV stopped, so this phone stops too and says why.
        final flyHost = watchTogether.flyHostName;
        if (flyHost != null) showFlyTvStoppedNotice(flyHost);
        // Watch Together playback lives in the profile navigator; root-level
        // dialogs/profile picker must not be affected.
        if (!mounted) return;
        final navigator = Navigator.of(context);
        bool isVideoPlayerOnTop = false;
        navigator.popUntil((route) {
          if (route.isCurrent) {
            isVideoPlayerOnTop = route.settings.name == kVideoPlayerRouteName;
          }
          return true;
        });
        if (isVideoPlayerOnTop && navigator.canPop()) {
          navigator.pop();
        }
      };
    } catch (e) {
      appLogger.w('Could not set up Watch Together callback', error: e);
    }
  }

  /// Play a video file the system hands to Pleya (Files, share sheet, Finder).
  void _setupOpenedFiles() => OpenedFileService.instance.attach(_onOpenedFile);

  /// Behind a route on the root navigator (profile chooser, dialog) the
  /// player would start out of sight, so the file waits until that route is
  /// gone; so does one that arrives while this screen is on its way out.
  /// [OpenedFileRouteObserver] offers it again.
  void _onOpenedFile(String path) {
    if (!mounted || isCoveredByOuterRoute(context)) {
      OpenedFileService.instance.defer(path);
      return;
    }
    unawaited(playOpenedFile(context, path));
  }

  /// Set up launcher shelf deep link handling for Android TV and tvOS taps.
  void _setupSystemShelfDeepLink() {
    if (!Platform.isAndroid && !PlatformDetector.isAppleTV()) return;

    final systemShelf = SystemShelfService();

    // Listen for deep links when app is already running (warm start)
    systemShelf.onShelfItemTap = (link) {
      appLogger.d('System shelf tap: ${link.contentId} (${link.action.name})');
      _handleShelfLink(link);
    };

    // Check for pending deep link from cold start
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final link = await systemShelf.getInitialDeepLink();
      if (link != null && mounted) {
        appLogger.d('System shelf initial deep link: ${link.contentId} (${link.action.name})');
        // Tapped before the app was there, so on the shelf of whoever was active
        // then; the choice may already have been made.
        unawaited(_handleShelfLink(link, tappedFor: context.read<ActiveProfileProvider?>()?.launchProfileId));
      }
    });
  }

  /// A link that came in while a profile was being chosen, with the profile it
  /// was tapped for. The shelf is that profile's, so choosing another one drops
  /// the link.
  ({ShelfDeepLink link, String? profileId})? _pendingShelfLink;

  String? get _activeProfileId => context.read<ActiveProfileProvider?>()?.activeId;

  void _offerPendingShelfLink() {
    final pending = _pendingShelfLink;
    if (pending == null || !mounted || _isBehindProfileChoice) return;
    _pendingShelfLink = null;
    unawaited(_handleShelfLink(pending.link, tappedFor: pending.profileId));
  }

  /// Handle a launcher shelf link: fetch the metadata, then resume playback or
  /// open the detail page depending on the link's action. [tappedFor] is whose
  /// shelf it was on, when that is not whoever is active now.
  Future<void> _handleShelfLink(ShelfDeepLink link, {String? tappedFor}) async {
    if (!mounted) return;
    final profileId = tappedFor ?? _activeProfileId;
    // The tap can arrive before the resume it causes.
    if (_isBehindProfileChoice || !_appInForeground) {
      _pendingShelfLink = (link: link, profileId: profileId);
      return;
    }
    if (profileId != null && profileId != _activeProfileId) return;

    final contentId = link.contentId;
    final parsed = SystemShelfService.parseContentId(contentId);
    if (parsed == null) {
      appLogger.w('System shelf: invalid content ID: $contentId');
      return;
    }

    final (serverId, ratingKey) = parsed;

    try {
      final multiServer = context.read<MultiServerProvider>();
      final client = multiServer.getClientForServer(serverId);

      if (client == null) {
        appLogger.w('System shelf: server $serverId not available');
        return;
      }

      final metadata = await client.fetchItem(ratingKey);

      if (metadata == null || !mounted) return;
      if (_isBehindProfileChoice || !_appInForeground) {
        _pendingShelfLink = (link: link, profileId: profileId);
        return;
      }
      if (profileId != _activeProfileId) return;

      if (link.startsPlaybackFor(metadata.kind)) {
        unawaited(navigateToVideoPlayer(context, metadata: metadata));
      } else {
        unawaited(navigateToMediaItemDetails(context, metadata));
      }
    } catch (e) {
      appLogger.e('System shelf: failed to navigate to media', error: e);
    }
  }

  /// Navigate to media when host switches content in Watch Together session
  Future<void> _navigateToWatchTogetherMedia(String ratingKey, ServerId serverId) async {
    if (!mounted) return; // Check before any context usage

    try {
      await navigateToWatchTogetherPlayback(context, ratingKey: ratingKey, serverId: serverId);
    } catch (e) {
      appLogger.e('WatchTogether: Failed to navigate to media', error: e);
    }
  }

  bool _companionRemoteSetup = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final localLibrary = context.read<LocalLibraryProvider?>();
    if (localLibrary != _localLibraryProvider) {
      _localLibraryProvider?.removeListener(_handleLocalLibraryChanged);
      _localLibraryProvider = localLibrary;
      _localLibraryProvider?.addListener(_handleLocalLibraryChanged);
      WidgetsBinding.instance.addPostFrameCallback((_) => _handleLocalLibraryChanged());
    }

    // Listen for offline/online transitions to refresh navigation & screens.
    // If the provider already observed a failed bind before this listener
    // attached, mirror that missed state after build.
    final provider = context.read<OfflineModeProvider?>();
    if (provider != null && provider != _offlineModeProvider) {
      _offlineModeProvider?.removeListener(_handleOfflineStatusChanged);
      _offlineModeProvider = provider;
      _offlineModeProvider!.addListener(_handleOfflineStatusChanged);
      if (!widget.isOfflineMode && !_isOffline && provider.isOffline) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _handleOfflineStatusChanged();
        });
      }
    }

    // Listen for Live TV / DVR availability changes
    final multiServer = context.read<MultiServerProvider>();
    if (multiServer != _multiServerProvider) {
      _multiServerProvider?.removeListener(_handleLiveTvChanged);
      _multiServerProvider = multiServer;
      _multiServerProvider!.addListener(_handleLiveTvChanged);
    }

    // Listen for the Jellyseerr/Overseerr session appearing/disappearing so the
    // Requests tab shows up (or hides) live.
    final seerr = context.read<SeerrProvider>();
    if (seerr != _seerrProvider) {
      _seerrProvider?.removeListener(_handleSeerrChanged);
      _watchlistProvider?.removeListener(_handleWatchlistChanged);
      _seerrProvider = seerr;
      _seerrProvider!.addListener(_handleSeerrChanged);
    }

    // Same for the kijklijst: its sources resolve asynchronously after a
    // profile bind, so the Watchlist destination appears once there is one.
    final watchlist = context.read<WatchlistProvider>();
    if (watchlist != _watchlistProvider) {
      _watchlistProvider?.removeListener(_handleWatchlistChanged);
      _watchlistProvider = watchlist;
      _watchlistProvider!.addListener(_handleWatchlistChanged);
    }

    // Wire up Companion Remote command routing (host devices only, once). An
    // iPhone or iPad hosts too, but only to receive Pleya Fly (A-23d).
    if (!_companionRemoteSetup && (PlatformDetector.shouldActAsRemoteHost(context) || pleyaFlyReceiveSupported())) {
      _companionRemoteSetup = true;
      _setupCompanionRemote();
    }

    final scopedRouteObserver = ProfileNavigationScope.of(context).routeObserver;
    if (scopedRouteObserver != _profileRouteObserver) {
      _profileRouteObserver?.unsubscribe(this);
      _profileRouteObserver = scopedRouteObserver;
      final route = ModalRoute.of(context);
      if (route is PageRoute<dynamic>) {
        scopedRouteObserver.subscribe(this, route);
      }
    }

    // My Pleya only exists on the mobile shell, and the screens list has to
    // agree with the tab list about that. Rebuild the screens when the answer
    // actually changes (a fold, a window resize) rather than on every build.
    //
    // The same holds for Films and Series, which only the iPhone gets: a fold
    // or a resize that turns a phone into a tablet has to drop two tabs and two
    // screens together, so both answers are read here and both feed the same
    // rebuild.
    //
    // Resolved here rather than in build() + addPostFrameCallback: that left a
    // one-frame window where _currentIndex (already reading the new
    // isMobile/isPhone through _getVisibleTabs) and _screens (still built for
    // the old ones) disagreed, so IndexedStack could show the wrong screen for
    // a frame right after a resize. didChangeDependencies always runs before
    // the build it precedes, so a synchronous field mutation here — no
    // setState needed — lands before that build ever reads either value.
    final isMobile = PlatformDetector.isMobile(context);
    final isPhone = PlatformDetector.isPhone(context);
    if (isMobile != _isMobile || isPhone != _isPhone) {
      _isMobile = isMobile;
      _isPhone = isPhone;
      _screens = _buildScreens(_isOffline);
      _currentTab = _normalizeTabForMode(_currentTab, _isOffline);
    }
  }

  void _setupCompanionRemote() {
    final companionRemote = context.read<CompanionRemoteProvider>();
    // A phone hosts only for Pleya Fly: whatever else arrives is dropped (A-23d).
    final handoffOnly = !PlatformDetector.shouldActAsRemoteHost(context);
    companionRemote.onHandoffCancelled = cancelPlaybackHandoff;
    installHostCommandRouting(
      companionRemote,
      handoffOnly: handoffOnly,
      isMounted: () => mounted,
      onHandoff: (command) {
        final request = PlaybackHandoffRequest.fromData(command.data);
        if (request == null) return;
        if (!companionRemote.peerIsHostUser) {
          // Another member of the Home: progress must land on their account, so switch to their profile first.
          unawaited(switchProfileForHandoff(context, request));
          return;
        }
        unawaited(receivePlaybackHandoff(context, request));
      },
      onCommand: (command) => CompanionRemoteReceiver.instance.handleCommand(command, context),
      // Meenemen (A-23e): a phone asks what plays; the open player answers.
      onFollow: (command) => unawaited(
        answerFlyFollowRequest(
          command.data,
          player: CompanionRemoteReceiver.instance.onFlyFollow,
          send: (data) => companionRemote.sendCommand(RemoteCommandType.syncState, data: data),
        ),
      ),
    );

    final receiver = CompanionRemoteReceiver.instance;

    receiver.onTabNext = () {
      final next = mainScreenAdjacentTabId(
        visibleTabs: _getVisibleTabs(_isOffline),
        currentTab: _currentTab,
        forward: true,
      );
      if (next != null) _selectTab(next);
    };
    receiver.onTabPrevious = () {
      final previous = mainScreenAdjacentTabId(
        visibleTabs: _getVisibleTabs(_isOffline),
        currentTab: _currentTab,
        forward: false,
      );
      if (previous != null) _selectTab(previous);
    };
    receiver.onTabDiscover = () => _selectTab(NavigationTabId.discover);
    receiver.onTabLibraries = () => _selectTab(NavigationTabId.libraries);
    receiver.onTabSearch = () => _selectTab(NavigationTabId.search);
    receiver.onTabDownloads = () => _selectTab(NavigationTabId.downloads);
    receiver.onTabSettings = () => _selectTab(NavigationTabId.settings);
    receiver.onHome = () => _selectTab(NavigationTabId.discover);
    receiver.onSearchAction = _openSearchWithQuery;
    unawaited(resumePendingPlaybackHandoff(context));
  }

  /// The single entry point to Zoeken from a surface that has no tab slot for
  /// it: the search icon in the mobile page header, on Home and on both
  /// landings (fase 2, [DEC-104]).
  ///
  /// It is a tab selection, not a route push and not an overlay layer above the
  /// `IndexedStack`. A push on the profile navigator would cover the tab bar,
  /// and `05-zoeken.png` shows the bar standing with Home lit. A layer would
  /// mount a second `SearchScreen` beside the one `_buildScreens` already
  /// builds, so every `search.*` automation id would name two nodes at once,
  /// which is the collision `AutomationIds.myPleyaSectionTile` documents. It
  /// would also need its own back handling, while `_handleMainBack` already
  /// returns to the first visible tab.
  ///
  /// `mainScreenSelectedBarTab` keeps Home lit while Zoeken is on screen, and
  /// `_selectTab` focuses the search field itself.
  void _openSearch() => _openSearchWithQuery(null);

  /// I4: the back chevron `05-zoeken.png` draws in Zoeken's own header.
  /// iOS has no system back gesture at this level the way Android's hardware
  /// back key does (`_handleMainBack`), so the phone build needs an explicit
  /// affordance back to wherever Zoeken was opened from — the same tab
  /// `mainScreenSelectedBarTab` already lights while Zoeken is on screen.
  void _closeSearch() {
    final tabs = _getVisibleTabs(_isOffline);
    final fallback = tabs.isNotEmpty ? tabs.first.id : null;
    final target = _searchOpenedFromTab ?? fallback;
    if (target != null) _selectTab(target);
  }

  /// Open the search tab and, when a finished query came with it (companion
  /// remote, Assistant voice search), run it straight away.
  void _openSearchWithQuery(String? query) {
    _selectTab(NavigationTabId.search);
    if (query == null || query.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_searchKey.currentState case final SearchInputFocusable searchable) {
        searchable.submitSearchQuery(query);
      }
    });
  }

  /// Android Assistant / TV global search ("search X in Pleya").
  void _listenForExternalSearchQueries() {
    unawaited(SpeechSearchService.instance.startListeningForSearchIntents());
    _externalSearchSubscription = SpeechSearchService.instance.externalQueries.listen((query) {
      if (mounted) _openSearchWithQuery(query);
    });
  }

  CompanionHostKeeper? _hostKeeper;
  bool _appInForeground = true;

  int _identityRefreshes = 0;

  /// Set when tvOS suspended the app: its sockets may be gone on return.
  bool _hostSuspended = false;

  /// Starts the host and keeps it alive ([CompanionHostKeeper]). The start
  /// used to run once; a failure then, with a Pleya Server account not bound
  /// yet, left Pleya Fly dead until Pleya restarted.
  Future<void> _autoStartCompanionRemoteServer() {
    final keeper = _hostKeeper ??= CompanionHostKeeper(
      wanted: _companionHostWanted,
      isRunning: () => mounted && context.read<CompanionRemoteProvider>().isHostServerRunning,
      start: () async {
        if (!mounted) return false;
        final ok = await (pleyaFlyReceiveSupported()
            ? startPleyaFlyReceiveHost(context)
            : startCompanionRemoteHost(context));
        // A fresh host has fresh sockets, whatever happened before.
        if (ok) _hostSuspended = false;
        return ok;
      },
      isStale: _companionHostStale,
      // Not stopHandoffOnlyHost: that withdraws the wish to receive a fly.
      stop: () async {
        if (!mounted) return;
        final companionRemote = context.read<CompanionRemoteProvider>();
        // The state may have changed while the addresses were read.
        if (!companionRemote.isHost || companionRemote.hostHasClient || companionRemote.outgoingFlyActive) return;
        await companionRemote.stopHostServer();
      },
      refresh: _refreshCompanionIdentities,
    );
    return keeper.ensure();
  }

  Future<bool> _companionHostWanted() async {
    if (!mounted || _isOffline) return false;
    final companionRemote = context.read<CompanionRemoteProvider>();
    // A client session (a fly to another device) holds the peer service; the
    // host comes back when it ends.
    if (companionRemote.isInSession && !companionRemote.isHost) return false;
    if (companionRemote.outgoingFlyActive) return false;
    final settings = await SettingsService.getInstance();
    if (pleyaFlyReceiveSupported()) {
      return _appInForeground && settings.read(SettingsService.enablePleyaFlyReceive);
    }
    return settings.read(SettingsService.enableCompanionRemoteServer);
  }

  Future<bool> _companionHostStale() async {
    if (!mounted) return false;
    final companionRemote = context.read<CompanionRemoteProvider>();
    // Only once the app is back in front: a check that runs before tvOS
    // freezes the app must not spend the flag meant for the return.
    // Not on a phone: its host stops on pause and starts fresh on resume.
    if (!pleyaFlyReceiveSupported() && _hostSuspended && _appInForeground) {
      _hostSuspended = false;
      if (!companionRemote.hostHasClient) return true;
    }
    return companionRemote.hostAddressesChanged();
  }

  /// A host that started while a Pleya Server account was not bound yet
  /// announces only the other accounts. Build the identities again until none
  /// is missing; a change restarts the host under them.
  Future<void> _refreshCompanionIdentities() async {
    if (!mounted) return;
    final companionRemote = context.read<CompanionRemoteProvider>();
    if (!companionRemote.hostIdentitiesIncomplete) {
      _identityRefreshes = 0;
      return;
    }
    if (companionRemote.hostHasClient || companionRemote.outgoingFlyActive) return;
    // Every check for the first minutes, then every quarter of an hour: an
    // account that will not come back (a revoked sign-in) must not fill the log.
    final n = _identityRefreshes++;
    if (n >= 5 && n % 15 != 0) return;
    await ensureCompanionRemoteCrypto(context, forHostUpkeep: true);
  }

  @override
  void dispose() {
    tvContentRouteRegistry.detach(_pushTvContentRoute);
    OpenedFileService.instance.detach(_onOpenedFile);
    if (kPleyaVerify) {
      AutomationNavigationHooks.instance.unregisterSelectTab(_selectTab);
    }
    WidgetsBinding.instance.removeObserver(this);
    ProfileSwitchScreen.gateOpen.removeListener(_onProfileGateChanged);
    _profileRouteObserver?.unsubscribe(this);
    if (PlatformDetector.isDesktopOS()) {
      windowManager.removeListener(this);
      windowManager.setPreventClose(false);
    }
    _offlineModeProvider?.removeListener(_handleOfflineStatusChanged);
    _localLibraryProvider?.removeListener(_handleLocalLibraryChanged);
    _multiServerProvider?.removeListener(_handleLiveTvChanged);
    _seerrProvider?.removeListener(_handleSeerrChanged);
    if (_bindingSettleListener != null) {
      _activeProfileForListener?.removeListener(_bindingSettleListener!);
    }
    _activeProfileForListener?.removeListener(_onActiveProfileChanged);
    _serverStatusSub?.cancel();
    for (final start in _downloadServers.values) {
      start.cancel();
    }
    _startupSettleTimeout?.cancel();
    _startupSettleTimeout = null;
    _focus.removeListener(_handleSidebarFocusChanged);
    _focus.dispose();
    _tvRingSettle.dispose();
    _tvNav.dispose();
    _tvNavNodes.dispose();
    _setTvosMenuPassthrough(false);

    _hostKeeper?.dispose();
    // Clean up companion remote callbacks
    if (_companionRemoteSetup) {
      final receiver = CompanionRemoteReceiver.instance;
      receiver.onTabNext = null;
      receiver.onTabPrevious = null;
      receiver.onTabDiscover = null;
      receiver.onTabLibraries = null;
      receiver.onTabSearch = null;
      receiver.onTabDownloads = null;
      receiver.onTabSettings = null;
      receiver.onHome = null;
      receiver.onSearchAction = null;
    }
    unawaited(_externalSearchSubscription?.cancel());

    super.dispose();
  }

  @override
  void onWindowClose() {
    exit(0);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _appInForeground = true;
    if (state == AppLifecycleState.paused || state == AppLifecycleState.detached) {
      _appInForeground = false;
      _hostSuspended = true;
    }
    if (_companionRemoteSetup) unawaited(_followLifecycleWithPleyaFlyHost(state));
    // A phone's resume already went through the keeper, just above.
    if (state == AppLifecycleState.resumed && !pleyaFlyReceiveSupported()) unawaited(_hostKeeper?.ensure());
    if (state == AppLifecycleState.resumed && !_isBehindProfileChoice) {
      // Only show profile selection on resume for mobile platforms.
      // On desktop, "resumed" fires on every window focus gain (alt-tab, click),
      // which is too frequent — the initial prompt on startup is sufficient.
      if (MainScreen.debugAskProfileOnResume ?? (Platform.isAndroid || Platform.isIOS)) {
        unawaited(_showProfileSelectionOnResume());
      }
    }
  }

  /// iOS drops the sockets of a suspended app, so the Pleya Fly host runs only
  /// in the foreground (A-23d).
  Future<void> _followLifecycleWithPleyaFlyHost(AppLifecycleState state) async {
    try {
      final settings = await SettingsService.getInstance();
      if (!mounted) return;
      final companionRemote = context.read<CompanionRemoteProvider>();
      await followLifecycleWithPleyaFlyHost(
        state,
        receiveSupported: pleyaFlyReceiveSupported(),
        enabled: settings.read(SettingsService.enablePleyaFlyReceive),
        // Through the keeper where it exists: two starts at once would make
        // the second report a failure while the host comes up.
        start: () async {
          if (_isOffline || !mounted) return;
          final keeper = _hostKeeper;
          if (keeper != null) return keeper.ensure();
          await startPleyaFlyReceiveHost(context);
        },
        stop: companionRemote.stopHandoffOnlyHost,
      );
    } catch (e) {
      appLogger.e('CompanionRemote: Pleya Fly host did not follow the lifecycle', error: e);
    }
  }

  Future<void> _showProfileSelectionOnResume() async {
    // Before the first await, so a second resume or a link does not slip in
    // while the setting is read.
    _isShowingProfileSelection = true;
    try {
      final settingsService = await SettingsService.getInstance();
      if (!mounted || !settingsService.read(SettingsService.requireProfileSelectionOnOpen)) return;
      if (!context.read<ActiveProfileProvider>().hasMultipleProfiles) return;
      await _askForProfile();
    } finally {
      _isShowingProfileSelection = false;
      _offerPendingShelfLink();
    }
  }

  /// IndexedStack that disables tickers for offscreen children to prevent
  /// animation controllers on non-visible tabs from scheduling frames.
  Widget _buildTickerAwareStack() {
    return Column(
      children: [
        // Hoofdstuk 18.4: on TV a rejected token may not put a permanent
        // full-width red strip over Home, Films, Series and Search. The 10-foot
        // surface says it once, small, on the destination that can actually fix
        // it — the attention dot on Mijn Pleya (`TvTopNavigation`), leading to
        // the Servers screen that names the concrete server.
        //
        // Every other form factor keeps the banner exactly as it was: on a
        // phone or a desktop window the top strip is a reasonable place for it,
        // and it is the only affordance those layouts have.
        if (!_isTvShell) const AuthErrorBanner(),
        Expanded(
          child: mainScreenDestinationStack(
            screens: _screens,
            currentIndex: _currentIndex,
            stackKey: _destinationStackKey,
          ),
        ),
      ],
    );
  }

  /// On the phone, Home (inside [DiscoverScreen]) and both fase-2 landings
  /// all watch the same `DiscoverProvider`, and `IndexedStack` keeps every
  /// tab's screen mounted, offstage ones included. One `DiscoverProvider.load()`
  /// therefore rebuilds and resorts all three at once, even though only one
  /// is visible. Accepted rather than fixed: `TickerMode(enabled: false)`
  /// already stops the offstage two from animating, so the extra cost is a
  /// layout pass with nothing on screen to show for it, and splitting three
  /// screens onto separate provider instances is a bigger architectural
  /// change than this review round's scope covers.
  List<Widget> _buildScreens(bool offline) {
    return [
      for (final tab in _getVisibleTabs(offline))
        switch (tab.id) {
          // `onManageServers` is hoofdstuk 14.7's escape from a source
          // picker with nothing reachable, and only this shell can change
          // tab — same reasoning as the discovery landings below, extended
          // to the Home hero's fase-6 activation wiring. `onOpenSearch`
          // opens Zoeken from the iPhone Home header (iOS Unified 2026
          // fase 2, DEC-104); both callbacks coexist since Home renders on
          // every form factor.
          // MOC-23 (PB-12): offline, TV's Home keeps its tab (see
          // `NavigationTab.getVisibleTabs`) but swaps in the offline
          // candidate instead of `DiscoverScreen`, which has nothing to show
          // without a server. Every other platform still loses Home offline
          // entirely, so this branch never runs there.
          NavigationTabId.discover when _isTvShell && offline => TvOfflineHomeScreen(
            isReconnecting: _isReconnecting,
            onReconnect: _triggerReconnect,
            onManageServers: _manageServers,
          ),
          NavigationTabId.discover => DiscoverScreen(
            key: _discoverKey,
            onManageServers: _manageServers,
            onOpenSearch: _openSearch,
          ),
          // Fase 6 of docs/tvos-unified-experience.md (hoofdstuk 10.2a,
          // DEC-064): the discovery landing, one level above the fase-5
          // complete catalog those screens still are behind "Alles
          // bekijken". TV only; the phone gets the fase-2 landings below
          // (the `isPhone` gate in `getVisibleTabs`).
          NavigationTabId.movies when offline =>
            _isMobile
                ? MobileCatalogScreen(kind: MobileCatalogKind.movies, onSearchTap: _openSearch, isTabRoot: true)
                : TvUnifiedCatalogScreen(
                    catalog: context.read<UnifiedCatalogs>().movies,
                    title: MobileCatalogKind.movies.title,
                  ),
          NavigationTabId.series when offline =>
            _isMobile
                ? MobileCatalogScreen(kind: MobileCatalogKind.series, onSearchTap: _openSearch, isTabRoot: true)
                : TvUnifiedCatalogScreen(
                    catalog: context.read<UnifiedCatalogs>().shows,
                    title: MobileCatalogKind.series.title,
                  ),
          NavigationTabId.movies when !_isPhone => TvMoviesLandingScreen(
            landingKey: _moviesKey,
            onManageServers: _manageServers,
            onOpenAll: () => _openTvCompleteCatalog(TvDestinationId.movies),
          ),
          NavigationTabId.series when !_isPhone => TvSeriesLandingScreen(
            landingKey: _seriesKey,
            onManageServers: _manageServers,
            onOpenAll: () => _openTvCompleteCatalog(TvDestinationId.series),
          ),
          // The phone gets the fase-2 landings; TV renders Films and Series
          // above and everything else never sees these two tabs at all (the
          // `isPhone` gate in `getVisibleTabs`), so the trailing empty branch
          // stays only for the form factors that can hold the tab without a
          // screen.
          NavigationTabId.series when _isPhone => MobileLandingScreen(
            key: _seriesKey,
            kind: MobileLandingKind.series,
            onSearchTap: _openSearch,
          ),
          NavigationTabId.movies when _isPhone => MobileLandingScreen(
            key: _moviesKey,
            kind: MobileLandingKind.movies,
            onSearchTap: _openSearch,
          ),
          NavigationTabId.movies || NavigationTabId.series => const SizedBox.shrink(),
          // Northstar 15: the phone gets its own picker landing (a grid of
          // library cards, mockup 15-bibliotheken.png) rather than the shared
          // screen's auto-select-the-first-library behaviour. Desktop and TV
          // keep `LibrariesScreen` unchanged, same split DEC-092 made for TV.
          NavigationTabId.libraries when _isPhone => MobileLibrariesScreen(
            key: _mobileLibrariesKey,
            onLibrarySelected: _handleLibrariesScreenSelected,
            onBack: () => _selectTab(NavigationTabId.myPleya),
            onOpenSearch: _openSearch,
            onOpenWatchlist: () => _selectTab(NavigationTabId.watchlist),
          ),
          NavigationTabId.libraries => LibrariesScreen(
            key: _librariesKey,
            onLibraryOrderChanged: _onLibraryOrderChanged,
            onLibrarySelected: _handleLibrariesScreenSelected,
          ),
          NavigationTabId.liveTv => LiveTvScreen(key: _liveTvKey),
          NavigationTabId.search => SearchScreen(
            key: _searchKey,
            onManageServers: _manageServers,
            onBack: _isPhone ? _closeSearch : null,
          ),
          NavigationTabId.requests when _isPhone => SeerrDiscoverScreen(
            onBack: () => _selectTab(NavigationTabId.myPleya),
          ),
          NavigationTabId.requests => const SeerrDiscoverScreen(),
          NavigationTabId.downloads => DownloadsScreen(
            key: _downloadsKey,
            onBack: _isPhone ? () => _selectTab(NavigationTabId.myPleya) : null,
          ),
          NavigationTabId.settings => SettingsScreen(key: _settingsKey),
          NavigationTabId.watchlist => WatchlistScreen(key: _watchlistKey),
          // Fase 7: TV gets its own personal hub ([DEC-063] replaces the TV
          // half of [DEC-023]). Mobile keeps `MyPleyaScreen`, which says in its
          // own doc comment that a phone list is not a 10-foot surface.
          NavigationTabId.myPleya =>
            _isTvShell
                ? TvMyPleyaScreen(key: _tvMyPleyaKey, onExitUp: _focusSidebar, onOpenSection: _openTvMyPleyaSection)
                : MyPleyaScreen(
                    key: _myPleyaKey,
                    onOpenTab: _selectTab,
                    onOpenLibraryPicker: _isPhone ? _showLibraryQuickPicker : null,
                  ),
        },
    ];
  }

  /// Normalize tab ID when switching between offline/online modes.
  /// Preserves the current tab if it exists in the new mode, otherwise defaults to first tab.
  NavigationTabId _normalizeTabForMode(NavigationTabId currentTab, bool isOffline) {
    final tabs = _getVisibleTabs(isOffline);
    if (tabs.any((t) => t.id == currentTab)) return currentTab;
    return _defaultTabForMode(isOffline);
  }

  NavigationTabId _defaultTabForMode(bool isOffline) => NavigationTab.resolveDefaultTab(
    isOffline: isOffline,
    hasLiveTv: _hasLiveTv,
    hasSeerr: _hasSeerr,
    hasWatchlist: _hasWatchlist,
    isMobile: _isMobile,
    isPhone: _isPhone,
    preferredStartup: SettingsService.instanceOrNull?.read(SettingsService.startupSection),
  );

  void _triggerReconnect() {
    if (_isReconnecting) return;
    setState(() => _isReconnecting = true);

    final multiServerProvider = context.read<MultiServerProvider>();
    final serverManager = multiServerProvider.serverManager;
    final activeProfile = context.read<ActiveProfileProvider>();
    final binder = context.read<ActiveProfileBinder>();
    unawaited(() async {
      try {
        binder.start();
        // Health check first so stale "online" servers get marked offline before
        // we snapshot the offline list for reconnection.
        await serverManager.checkServerHealth();
        await serverManager.reconnectOfflineServers(forceRediscovery: true);
        if (!mounted) return;
        if (shouldRetryActiveProfileBindAfterReconnect(
          hasActiveProfile: activeProfile.active != null,
          hasVisibleConnectedServers: multiServerProvider.hasConnectedServers,
          hasManagerOnlineServers: serverManager.onlineServerIds.isNotEmpty,
          hasKnownOfflineServers: serverManager.offlineServerIds.isNotEmpty,
        )) {
          await binder.rebindActive();
        }
        if (!mounted) return;
        if (multiServerProvider.hasConnectedServers) {
          _offlineUntilConnected = false;
          _handleOfflineStatusChanged();
        }
      } finally {
        setStateIfMounted(() => _isReconnecting = false);
      }
    }());
  }

  Future<void> _loadTvLiveTvCapability() async {
    final remembered = await TvLiveTvCapabilityStore.read();
    if (!mounted || remembered == _tvLiveTvRemembered) return;
    _tvLiveTvRemembered = remembered;
    _syncTvDestinations();
  }

  void _handleLiveTvChanged() {
    final hasLiveTv = _multiServerProvider?.hasLiveTv ?? false;
    if (hasLiveTv == _lastHasLiveTv) {
      // The availability did not move, but a check may just have become
      // conclusive — which is the only event that may retire a remembered
      // capability. Returning here would leave a Live TV item in the bar for a
      // profile that provably no longer has one.
      _syncTvDestinations();
      return;
    }
    _lastHasLiveTv = hasLiveTv;

    setState(() {
      _screens = _buildScreens(_isOffline);
      _currentTab = _normalizeTabForMode(_currentTab, _isOffline);
    });
    _syncTvDestinations();
    _updateTvosMenuPassthrough();

    // A preferred startup section (only Live TV can be deferred) just became
    // available — switch to it via _selectTab so it gets the usual visibility
    // and focus handling. _selectTab clears _pendingStartupTab.
    final pending = _pendingStartupTab;
    if (pending != null && _getVisibleTabs(_isOffline).any((t) => t.id == pending)) {
      _selectTab(pending);
    }
  }

  void _handleSeerrChanged() {
    final hasSeerr = _seerrProvider?.isConfigured ?? false;
    if (hasSeerr == _lastHasSeerr) return;
    _lastHasSeerr = hasSeerr;
    if (!mounted) return;

    setState(() {
      _screens = _buildScreens(_isOffline);
      _currentTab = _normalizeTabForMode(_currentTab, _isOffline);
    });
    _updateTvosMenuPassthrough();
  }

  void _handleWatchlistChanged() {
    final hasWatchlist = _watchlistProvider?.hasWatchlist ?? false;
    if (hasWatchlist == _lastHasWatchlist) return;
    _lastHasWatchlist = hasWatchlist;
    if (!mounted) return;

    setState(() {
      _screens = _buildScreens(_isOffline);
      _currentTab = _normalizeTabForMode(_currentTab, _isOffline);
    });
    _updateTvosMenuPassthrough();
  }

  void _handleOfflineStatusChanged() {
    final hasVisibleConnectedServers = context.read<MultiServerProvider>().hasConnectedServers;
    if (hasVisibleConnectedServers) _offlineUntilConnected = false;
    final providerOffline = _offlineModeProvider?.isOffline ?? false;
    final newOffline = shouldRenderMainScreenOffline(
      providerOffline: providerOffline,
      startupOfflineUntilConnected: _offlineUntilConnected,
      hasVisibleConnectedServers: hasVisibleConnectedServers,
    );

    if (newOffline == _isOffline) return;

    final previousTab = _currentTab;
    final wasOffline = _isOffline;
    // Captured before the rebuild below: coming back online prunes the TV
    // bar's reconnect item (`TvTopNavigation.showReconnect` goes false), and
    // unlike a `TvDestinationId` disappearing, `TvNavigationCoordinator`
    // never tracked this node, so nothing else notices it just went away
    // with the remote's focus on it. Codex challenge, OFF-1 follow-up: the
    // remote would be left on a focus stop that no longer exists, so arrow
    // presses would have nothing to move.
    final reconnectWasFocused = _isTvShell && _tvNavNodes.isFocused(tvReconnectFocusKey);
    final barWasFocused = _isTvShell && _tvNavNodes.hasFocus;
    NavigationTabId? restoredTab;
    setState(() {
      _isReconnecting = false;
      _isOffline = newOffline;
      _screens = _buildScreens(_isOffline);
      _selectedLibraryGlobalKey = _isOffline ? null : _selectedLibraryGlobalKey;

      if (_isOffline) {
        // Remember the online tab so we can restore it when reconnecting.
        if (!wasOffline) {
          _lastOnlineTabId = previousTab;
        }

        final normalizedTab = _normalizeTabForMode(_currentTab, _isOffline);
        _currentTab = normalizedTab;

        // Track if we auto-switched to Downloads because the previous tab was unavailable.
        _autoSwitchedToDownloads =
            previousTab != NavigationTabId.downloads && normalizedTab == NavigationTabId.downloads;
      } else {
        // Coming back online: restore the last online tab if we forced a switch to Downloads.
        if (_autoSwitchedToDownloads) {
          // Applied through `_selectTab` below, after the bar has its online
          // destinations back: a bare `_currentTab` assignment here skipped
          // `onTabHidden`, the Verify route state and the bar (OFF5b).
          _currentTab = _normalizeTabForMode(_currentTab, _isOffline);
          restoredTab = _normalizeTabForMode(_lastOnlineTabId ?? NavigationTabId.discover, _isOffline);
        } else {
          _currentTab = _normalizeTabForMode(_currentTab, _isOffline);
        }
        _autoSwitchedToDownloads = false;
      }
    });
    // The TV top nav bar owns its own destination list (`_tvNav`), separate
    // from `_screens`/`_currentTab` above — without this, an offline flip
    // left Home/Series/Films/Search as focusable pills whose Select did
    // nothing, because the bar was never told the mode changed (MOC-23a).
    _syncTvDestinations();
    if (restoredTab case final tab? when tab != _currentTab) _selectTab(tab, isUserInitiated: false);
    _updateTvosMenuPassthrough();

    // Refresh sidebar focus after rebuilding navigation
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // A restore moves the bar's ring to the restored destination; the node
      // the remote is on has to follow, or the ring and the page disagree.
      if (shouldRecoverTvTopNavFocusAfterReconnect(
            reconnectItemWasFocused: reconnectWasFocused,
            isOfflineNow: _isOffline,
          ) ||
          (restoredTab != null && barWasFocused)) {
        // The item the remote was on just left the tree; land it on the bar's
        // own current item instead of leaving it with nothing focused.
        _focusSidebar();
        return;
      }
      _sideNavKey.currentState?.focusActiveItem();
    });

    // Ensure profile settings are warmed when coming back online
    if (!_isOffline) {
      unawaited(() async {
        final mp = context.read<MultiServerProvider>();
        final binder = context.read<ActiveProfileBinder>();
        binder.start();
        if (!mp.hasConnectedServers && context.read<ActiveProfileProvider>().active != null) {
          await binder.rebindActive();
          if (!mounted) return;
        }
        await context.userProfile.initialize();
        if (!mounted) return;
        await _primeOnlineServices(mp.serverManager);
      }());
    }
  }

  void _focusSidebar() {
    // On TV "the sidebar" is the top navigation. One method rather than two,
    // because every content screen already calls this to leave content and
    // none of them should have to know which shell they are in — see
    // [TvRootShell]'s note on the reused vocabulary.
    if (_isTvShell) {
      // The remote is going back to the bar, so a content-focus intent that has
      // not been satisfied yet is void. Without this, a DOWN pressed while the
      // first server was still answering would still be honoured a second later
      // — pulling the viewer out of the bar they had deliberately walked back
      // to (P2).
      _tvContentFocus.cancel();
      // The same rule for a nested route still retrying its focus entry
      // (`TvNestedSurface`, up to five seconds while content lands late):
      // left running, its next tick pulls the remote straight back out of the
      // bar. Under a collapsible bar (DEC-115) that reads as the bar opening and
      // snapping shut again.
      _tvNav.activeNestedRoute?.surfaceKey.currentState?.cancelPendingEntry();
      final target = _tvNav.active;
      if (PlatformDetector.isAppleTV()) {
        // NAV-GLASS1: fence pending content work, then focus the active item
        // now so a deferred restore cannot overwrite the next remote step.
        _focus.focusSidebar(focusActiveItem: () {});
        _focusTvPill(target);
      } else {
        // The scope's own request restores the pill it last held, and the
        // page's pill follows a frame later (a pill that just came back into
        // the bar has no element before that). Since the ring on a pill is
        // the page (DEC-194), that restored pill would switch the page on the
        // way up; `_focusTvDestination` ignores it while this request is the
        // live one (review 593-I1).
        _focus.focusSidebar(
          focusActiveItem: () {
            _tvBarEntry = null;
            if (!mounted) return;
            if (_tvNavNodes.get(target.focusKey).canRequestFocus) {
              _focusTvPill(target);
              return;
            }
            // The page's pill cannot take the remote: make the page the pill
            // the scope restored, so ring and page still agree (593-R2-M3).
            final held = _tvNav.destinations.where((d) => _tvNavNodes.isFocused(d.focusKey)).firstOrNull;
            if (held != null) _focusTvDestination(held);
          },
        );
        _tvBarEntry = (target: target, intent: _focus.intent);
      }
      return;
    }
    // Capture target before requestFocus() auto-focuses a sidebar descendant
    // and overwrites lastFocusedKey (e.g. to the Libraries toggle button).
    final targetKey = _sideNavKey.currentState?.lastFocusedKey;
    _focus.focusSidebar(
      focusActiveItem: () {
        if (!mounted) return;
        _sideNavKey.currentState?.focusActiveItem(targetKey: targetKey);
      },
    );
  }

  void _focusContent({bool restorePreviousFocus = true}) {
    // Arming happens here rather than at each call site, because *every* way
    // the focus is deliberately moved into content goes through this method —
    // DOWN out of the bar, a re-select of the active destination, a nested
    // route opening. A screen that cannot satisfy it yet leaves it armed, and
    // consumes it when its content finally lands (P2).
    if (_isTvShell) {
      // DOWN inside a sweep's settle window: the page under the ring first,
      // so the remote goes into the page the ring is on (DEC-194).
      _tvRingSettle.flush();
      _tvContentFocus.arm(restorePreviousFocus ? TvContentFocusIntent.restore : TvContentFocusIntent.primary);
    }
    _focus.focusContent(
      restorePreviousFocus: restorePreviousFocus,
      focusDefault: () {
        if (!mounted) return;
        // A nested route is what the viewer is looking at; the destination's
        // own screen is offstage behind it, and focusing that would put the
        // remote on something invisible (hoofdstuk 7.5 step 2's stack).
        if (_isTvShell && _tvNav.activeCanPop) {
          _focusTvNestedRoute();
          return;
        }
        if (_screenKeyFor(_currentTab)?.currentState case final FocusableTab focusable) {
          focusable.focusActiveTabIfReady();
        }
      },
    );
  }

  /// The rail is drawn from [SidebarFocusCoordinator.isSidebarFocused], so the
  /// screen has to rebuild when it moves — including when it moves because the
  /// focus tree moved rather than because this screen asked for it.
  void _handleSidebarFocusChanged() {
    if (!mounted) return;
    setStateIfMounted(() {});
    _updateTvosMenuPassthrough();
  }

  void _handleSidebarInteractionExpandedChanged(bool expanded) {
    if (_isSidebarInteractionExpanded == expanded) return;
    setState(() => _isSidebarInteractionExpanded = expanded);
  }

  void _handleOverlaySheetOpenChanged(bool open) {
    if (_isOverlaySheetOpen == open) return;
    _isOverlaySheetOpen = open;
    _updateTvosMenuPassthrough();
    if (!open) WidgetsBinding.instance.addPostFrameCallback((_) => _offerPendingAndroidUpdate());
  }

  double _sideNavigationWidth(BuildContext context, {required bool alwaysExpanded}) {
    final isExpanded = alwaysExpanded || _isSidebarFocused || _isSidebarInteractionExpanded;
    return isExpanded
        ? SideNavigationRailState.expandedWidth
        : SideNavigationRailState.collapsedWidthForContext(context);
  }

  bool get _shouldPassTvosMenuToSystem {
    final tabs = _getVisibleTabs(_isOffline);
    return shouldPassTvosMenuToSystem(
      isAppleTV: PlatformDetector.isAppleTV(),
      isShowingProfileSelection: _isBehindProfileChoice,
      isOverlaySheetOpen: _isOverlaySheetOpen,
      isRouteCurrent: ModalRoute.of(context)?.isCurrent == true,
      // Inside a sweep's settle window ring and page can differ, so Menu stays
      // the app's until the page has caught up (review 593-M2).
      isSidebarFocused: _isSidebarFocused && !_tvRingSettle.isPending,
      hasVisibleTabs: tabs.isNotEmpty,
      // Fase 7: a nested Mijn Pleya section is a route the app can still pop,
      // so Menu belongs to the app, not to the system, until it is closed.
      isCurrentTabRoot: tabs.isNotEmpty && _currentTab == tabs.first.id && !(_isTvShell && _tvNav.activeCanPop),
    );
  }

  void _setTvosMenuPassthrough(bool enabled) {
    if (!PlatformDetector.isAppleTV()) return;
    unawaited(TvosSystemNavigationService.setMenuPassthroughEnabled(enabled));
  }

  void _updateTvosMenuPassthrough() {
    if (!mounted) return;
    _setTvosMenuPassthrough(_shouldPassTvosMenuToSystem);
  }

  /// Opens the management profile picker with the same Menu bracket the
  /// launch gate already uses (`_promptForInitialProfileSelection`).
  ///
  /// [AccountUiActions.openProfiles] pushes on the **root** navigator, and
  /// this screen's route observer watches the *profile* navigator, so
  /// `didPushNext` never fires for it — nothing else would lower the
  /// passthrough. The chip is pressed from exactly the state that raised it
  /// (bar focused, tab root), so without this the picker opens with Menu
  /// still handed to UIKit and the first Menu press leaves the app instead of
  /// closing the picker.
  Future<void> _openProfilesFromShell() async {
    _isShowingProfileSelection = true;
    _setTvosMenuPassthrough(false);
    // PROF1: on TV the switch is mockup 21's gate, not the management list.
    await AccountUiActions.openProfiles(context, asGate: true);
    if (!mounted) return;
    _isShowingProfileSelection = false;
    _updateTvosMenuPassthrough();
    _offerPendingShelfLink();
  }

  /// A-24c: the profile chip opens the account menu (Wissel profiel,
  /// Uitloggen) instead of the picker itself.
  ///
  /// Same Menu bracket as [_openProfilesFromShell], for the same reason: the
  /// chip is pressed from the state that hands Menu to tvOS, and the first Menu
  /// press has to close the menu rather than leave the app. Each action runs
  /// through the door it always had: the gate picker through
  /// [_openProfilesFromShell], sign-out through [AccountUiActions.logout] with
  /// its own confirmation. Back, or a cancelled sign-out, returns the remote
  /// to the avatar.
  Future<void> _openAccountMenuFromShell() async {
    _isShowingProfileSelection = true;
    _setTvosMenuPassthrough(false);
    final action = await showTvAccountMenu(
      context,
      profileName: context.read<ActiveProfileProvider?>()?.active?.displayName,
    );
    if (!mounted) return;
    switch (action) {
      case TvAccountAction.switchProfile:
        await _openProfilesFromShell();
        if (mounted) _focusTvProfileChip();
        return;
      case TvAccountAction.logout:
        await AccountUiActions.logout(context);
        if (!mounted) return;
      case null:
        break;
    }
    _isShowingProfileSelection = false;
    _updateTvosMenuPassthrough();
    _offerPendingShelfLink();
    _focusTvProfileChip();
  }

  /// Puts the remote back on the avatar once the route above has gone.
  void _focusTvProfileChip() {
    if (_isBehindProfileChoice) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final node = _tvNavNodes.get(tvNavProfileFocusKey);
      if (node.canRequestFocus) node.requestFocus();
    });
  }

  /// Suppress stray back events after a child route pops.
  /// On Android TV the platform popRoute can arrive before the key events,
  /// so BackKeySuppressorObserver misses them and they leak into _handleBackKey.
  bool _suppressBackAfterPop = false;

  KeyEventResult _handleMainBack() {
    final tabs = _getVisibleTabs(_isOffline);
    final homeTab = tabs.isNotEmpty ? tabs.first.id : null;
    final now = DateTime.now();
    final lastBackPressAt = _lastBackPressAt;
    final hasRecentBackPress = lastBackPressAt != null && now.difference(lastBackPressAt) < _backExitWindow;

    final decision = mainBackKeyDecision(
      hasVisibleTabs: tabs.isNotEmpty,
      isAtHomeTab: homeTab != null && _currentTab == homeTab,
      isAppleTV: PlatformDetector.isAppleTV(),
      hasRecentBackPress: hasRecentBackPress,
    );

    switch (decision) {
      case MainBackDecision.noVisibleTabs:
        return KeyEventResult.handled;
      case MainBackDecision.goHome:
        _selectTab(homeTab!);
        _lastBackPressAt = null;
        return KeyEventResult.handled;
      case MainBackDecision.tvMenuPassthroughStale:
        // The tvOS engine normally passes root Menu presses through to UIKit.
        // If a stale event still reaches Flutter, avoid showing an exit
        // prompt that cannot be honored app-side.
        _lastBackPressAt = null;
        return KeyEventResult.handled;
      case MainBackDecision.exitNow:
        _lastBackPressAt = null;
        unawaited(AppExitService.requestExit());
        return KeyEventResult.handled;
      case MainBackDecision.armExitPrompt:
        _lastBackPressAt = now;
        showMainSnackBar(t.common.pressBackAgainToExit, duration: _backExitWindow);
        return KeyEventResult.handled;
    }
  }

  KeyEventResult _handleMainBackKeyAction(KeyEvent event) {
    if (!event.logicalKey.isBackKey) return KeyEventResult.ignored;

    if (BackKeyUpSuppressor.consumeIfSuppressed(event)) {
      return KeyEventResult.handled;
    }

    // AppleTV: KeyDown does the work, KeyUp is consumed silently. See the
    // matching comment in handleBackKeyAction for why the suppressor pattern
    // doesn't fit here.
    if (PlatformDetector.isAppleTV() && event is KeyDownEvent) {
      final result = _handleMainBack();
      if (result == KeyEventResult.handled) {
        BackKeyCoordinator.markHandled();
      }
      return result;
    }
    if (PlatformDetector.isAppleTV() && event is KeyUpEvent) {
      return KeyEventResult.handled;
    }

    if (event is KeyUpEvent) {
      final result = _handleMainBack();
      if (result == KeyEventResult.handled) {
        BackKeyCoordinator.markHandled();
      }
      return result;
    }
    if (event is KeyDownEvent || event is KeyRepeatEvent) {
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  KeyEventResult _handleBackKey(KeyEvent event) {
    if (ModalRoute.of(context)?.isCurrent != true) {
      return KeyEventResult.ignored;
    }

    if (_suppressBackAfterPop && event.logicalKey.isBackKey) {
      if (event is KeyUpEvent) _suppressBackAfterPop = false;
      return KeyEventResult.handled;
    }

    if (_isTvShell) {
      return switch (tvBackStep(hasNestedRoute: _tvNav.activeCanPop, isNavigationFocused: _isSidebarFocused)) {
        TvBackStep.popNested => handleBackKeyAction(event, _popTvNestedRoute),
        TvBackStep.focusTopNavigation => handleBackKeyAction(event, _focusSidebar),
        TvBackStep.rootContract => _handleMainBackKeyAction(event),
      };
    }

    if (!_isSidebarFocused) {
      // Content focused → move to sidebar
      return handleBackKeyAction(event, _focusSidebar);
    }

    return _handleMainBackKeyAction(event);
  }

  /// F11 toggles OS fullscreen from anywhere in the main UI. The in-player
  /// hotkey (default `f`) only works while the player is mounted; this is
  /// the escape hatch when fullscreen persists after the player closes.
  KeyEventResult _handleFullscreenShortcut(KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey != LogicalKeyboardKey.f11) return KeyEventResult.ignored;
    if (!PlatformDetector.isDesktopOS()) return KeyEventResult.ignored;

    unawaited(FullscreenStateManager().toggleFullscreen());
    return KeyEventResult.handled;
  }

  /// Handle Cmd+F (macOS) / Ctrl+F (Windows/Linux) to navigate to search.
  KeyEventResult _handleSearchShortcut(KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey != LogicalKeyboardKey.keyF) return KeyEventResult.ignored;

    final isMetaPressed = HardwareKeyboard.instance.isMetaPressed;
    final isControlPressed = HardwareKeyboard.instance.isControlPressed;

    final isMacShortcut = Platform.isMacOS && isMetaPressed && !isControlPressed;
    final isOtherShortcut = !Platform.isMacOS && isControlPressed && !isMetaPressed;

    if (!isMacShortcut && !isOtherShortcut) return KeyEventResult.ignored;
    if (_isOffline) return KeyEventResult.handled;

    _selectTab(NavigationTabId.search);
    if (_isSidebarFocused) _focusContent();
    // Schedule focus after the frame so the search screen is visible in the IndexedStack
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_searchKey.currentState case final SearchInputFocusable searchable) {
        searchable.focusSearchInput();
      }
    });
    return KeyEventResult.handled;
  }

  @override
  void didPush() {
    // Called when this route has been pushed (initial navigation)
    if (_currentTab == NavigationTabId.discover) {
      _onDiscoverBecameVisible();
    }
  }

  @override
  void didPushNext() {
    _setTvosMenuPassthrough(false);
    // Called when a child route is pushed on top (e.g., video player)
    if (_currentTab == NavigationTabId.discover) {
      if (_discoverKey.currentState case final TabVisibilityAware aware) {
        aware.onTabHidden();
      }
    }
  }

  @override
  void didPopNext() {
    // Suppress stray back key events from the pop that just returned us here
    _suppressBackAfterPop = true;
    // Auto-clear after 2 frames in case no back event arrives
    WidgetsBinding.instance.addPostFrameCallback((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _suppressBackAfterPop = false;
        _offerPendingAndroidUpdate();
      });
    });

    // Called when returning to this route from a child route (e.g., from video player)
    _updateTvosMenuPassthrough();
    if (_currentTab == NavigationTabId.discover) {
      if (_discoverKey.currentState case final TabVisibilityAware aware) {
        aware.onTabShown();
      }
      _onDiscoverBecameVisible();
    }
  }

  /// False only for Home on the TV shell with a nested route still open above
  /// its root; every other tab and shell shows its root when selected.
  bool _showsRootOf(NavigationTabId tab) =>
      !_isTvShell || tab != NavigationTabId.discover || _tvNav.showsRootOf(TvDestinationId.home);

  void _onDiscoverBecameVisible() {
    appLogger.d('Navigated to home');
    // Refresh content when returning to discover page
    if (_discoverKey.currentState case final Refreshable refreshable) {
      refreshable.refresh();
    }
  }

  void _onLibraryOrderChanged() {
    // Refresh side navigation when library order changes
    _sideNavKey.currentState?.reloadLibraries();
  }

  /// Invalidate cached data across screens after a profile switch.
  /// The [ActiveProfileBinder] has already pushed fresh per-server tokens
  /// into [MultiServerManager], so this just clears UI caches and refreshes
  /// the visible screens.
  ///
  /// [sameProfileRebind] is a rebind of the profile that was already active
  /// (a reconnect, a borrowed or removed connection). The viewer stays where
  /// they are then (OFF6): the nested routes and the focus memory belong to
  /// this same profile, so the privacy rule below does not apply.
  Future<void> _invalidateAllScreens({bool sameProfileRebind = false}) async {
    appLogger.d('Invalidating screen data after profile switch');

    // Hoofdstuk 7.6: "profielwissel → geheugen volledig wissen". A remembered
    // group id belongs to the profile it was stored under, and re-focusing it
    // for the next profile would be a privacy leak (hoofdstuk 22), not just an
    // odd jump. The Live TV capability is per profile in storage, so it is
    // re-read rather than carried over.
    if (_isTvShell) {
      if (!sameProfileRebind) {
        _tvNav.clearFocusMemory();
        _tvNav.clearNestedRoutes();
        _tvLiveTvRemembered = false;
      }
      // A rebind can change the server set, and Live TV with it.
      unawaited(_loadTvLiveTvCapability());
    }

    final multiServerProvider = context.read<MultiServerProvider>();
    final hiddenLibrariesProvider = context.read<HiddenLibrariesProvider>();
    final librariesProvider = context.read<LibrariesProvider>();
    final playbackStateProvider = context.read<PlaybackStateProvider>();

    // Drop volatile API cache rows before screens kick off their refetch.
    // Pinned rows back offline downloads and must survive profile switches.
    try {
      await ApiCache.instance.clearVolatile();
    } catch (e, st) {
      appLogger.w('Failed to clear ApiCache on profile switch', error: e, stackTrace: st);
    }

    await hiddenLibrariesProvider.refresh();
    if (!mounted) return;

    librariesProvider.clear();

    if (multiServerProvider.serverManager.serverIds.isNotEmpty) {
      if (!mounted) return;
      context.read<OfflineWatchSyncService>().onServersConnected();
      // Profile switches re-bind connections — give DownloadProvider a chance
      // to repopulate metadata that the per-backend caches now resolve.
      unawaited(context.read<DownloadProvider>().refreshMetadataFromCache());
      librariesProvider.initialize(multiServerProvider.aggregationService);
      await librariesProvider.refresh();
    }

    playbackStateProvider.clearShuffle();

    if (_discoverKey.currentState case final FullRefreshable refreshable) {
      refreshable.fullRefresh();
    }
    if (_librariesKey.currentState case final FullRefreshable refreshable) {
      refreshable.fullRefresh();
    }
    if (_searchKey.currentState case final FullRefreshable refreshable) {
      refreshable.fullRefresh();
    }

    // Refresh user-level settings (audio/sub defaults) for the new identity.
    if (mounted) {
      unawaited(context.userProfile.refreshProfileSettings());
    }
    if (sameProfileRebind && _isTvShell) _closeUnavailableTvMyPleyaSection();
  }

  /// OFF6: after a rebind of the same profile the open Mijn Pleya section
  /// stays, unless its tile is gone from the hub (a Seerr or a Tautulli that
  /// went with the connection). Then the hub comes back with the focus on it.
  ///
  /// ponytail: checked once, after the refresh above has settled. A provider
  /// that only reports its capability later cannot close the section; the
  /// section then shows its own empty or error state, as it does today.
  void _closeUnavailableTvMyPleyaSection() {
    final stack = _tvNav.nestedRoutesFor(TvDestinationId.myPleya);
    if (stack.isEmpty) return;
    const prefix = 'tvMyPleya_';
    final id = stack.first.id;
    if (!id.startsWith(prefix)) return;
    final section = TvMyPleyaSection.values.asNameMap()[id.substring(prefix.length)];
    final available = _tvMyPleyaKey.currentState?.availableSections;
    if (section == null || available == null || available.contains(section)) return;
    _tvNav.clearNestedRoutesFor(TvDestinationId.myPleya);
    if (_tvNav.active == TvDestinationId.myPleya) _focusContent(restorePreviousFocus: false);
  }

  /// `false` when [tab] is not visible in the current mode: the tab is
  /// unchanged, and the caller (`AutomationNavigationHooks`, ultimately
  /// `/v1/open`) can report that instead of polling out a full timeout
  /// waiting for a screen that was never going to mount.
  bool _selectTab(NavigationTabId tab, {bool isUserInitiated = true, bool ringFollows = true}) {
    // Guard: ignore if tab isn't available in current mode
    if (!_getVisibleTabs(_isOffline).any((t) => t.id == tab)) return false;

    // Fase 7, hoofdstuk 18.2: on TV these live inside Mijn Pleya rather than
    // beside Home (Settings has its own destination since A-24c). Every existing caller — the companion remote, a
    // "manage servers" action, `_selectLibrary` — keeps working and simply
    // arrives at the new place.
    if (_isTvShell) {
      if (_tvSectionForTab(tab) case final TvMyPleyaSection section) {
        _openTvMyPleyaSection(section);
        return true;
      }
      _tvNav.syncToTab(tab);
      // The ring is the page (DEC-194): a page changed from outside the bar
      // (Menu to Home, a deferred startup section, the companion remote) takes
      // the ring with it, also off the avatar or the reconnect item (review
      // 593-R2-M1), or a second Menu would leave the app with the ring never
      // having shown Home. The ring's own delayed switch passes
      // `ringFollows: false`: the ring has moved on by then, for instance to
      // the avatar after a fast sweep, and must stay there (review 593 I-1).
      if (ringFollows && _tvNavNodes.hasFocus && !_tvNavNodes.isFocused(_tvNav.active.focusKey)) {
        _focusTvPill(_tvNav.active);
      }
    }

    final previousTab = _currentTab;
    if (tab == NavigationTabId.search && previousTab != NavigationTabId.search) {
      _searchOpenedFromTab = previousTab;
    }
    setState(() {
      _currentTab = tab;
      // An explicit selection cancels any deferred startup-section switch.
      _pendingStartupTab = null;
      if (!_isOffline) {
        _lastOnlineTabId = tab;
      } else if (isUserInitiated && previousTab != tab) {
        // User made an explicit offline selection, so don't auto-restore later.
        // A bar-driven reselection (MOC-23a: the TV top nav recomputing after
        // an offline flip) is not that signal and must not cancel the restore.
        _autoSwitchedToDownloads = false;
      }
    });
    _updateTvosMenuPassthrough();

    if (previousTab != tab) {
      // Only AutomationScreen/AutomationRouteObserver gate this internally;
      // a bare AutomationEventLog.emit() call needs its own guard so a
      // normal build never accumulates event history for nothing.
      if (kPleyaVerify) {
        AutomationEventLog.instance.emit('navigation.tab_changed', {'from': previousTab.name, 'to': tab.name});
        AutomationRouteState.instance.updateTab(tab.name);
      }

      // Notify previous screen it's being hidden
      if (_screenKeyFor(previousTab)?.currentState case final TabVisibilityAware aware) {
        aware.onTabHidden();
      }
      // Notify and focus new screen. Not Home while a detail is still open
      // over it on TV (review N2): that detail is what is on screen, and
      // `_popTvNestedRoute` shows and refreshes Home once it closes.
      final newState = _screenKeyFor(tab)?.currentState;
      if (newState case final TabVisibilityAware aware when _showsRootOf(tab)) {
        aware.onTabShown();
      }
      // Not on the TV shell. There, moving the focus is the shell's decision
      // and nobody else's (P2): activating a destination in the bar leaves the
      // remote in the bar, and this line was the third of the three paths that
      // disagreed about that. Every TV route that *should* move the focus —
      // DOWN out of the bar, a re-select, opening a Mijn Pleya section or a
      // nested route — calls `_focusContent` explicitly, which arms the one
      // authority. On the rail and bottom-bar shells the old behaviour is
      // exactly right and is untouched.
      if (!_isTvShell) {
        if (newState case final FocusableTab focusable) {
          focusable.focusActiveTabIfReady();
        }
      }
    }

    // Discover: always refresh content (even on re-selection)
    if (!_isOffline && tab == NavigationTabId.discover && _showsRootOf(tab)) {
      _onDiscoverBecameVisible();
    }

    // Focus search input after rebuild so IndexedStack has made it visible.
    //
    // Not on the TV shell unless the viewer actually asked to go in. The ring
    // landing on Zoeken switches to Search without that request (DEC-194),
    // and the caret dropping into the field would strand the remote outside
    // the navigation. Same rule as the `!_isTvShell` guard
    // above, expressed against the one authority instead of a second flag:
    // DOWN and Select arm an intent, a destination switch does not.
    if (tab == NavigationTabId.search && (!_isTvShell || _tvContentFocus.hasPendingIntent)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_searchKey.currentState case final SearchInputFocusable searchable) {
          searchable.focusSearchInput();
        }
      });
    }
    return true;
  }

  /// Selects Mijn Pleya and opens [section] inside it.
  ///
  /// The navigator may not be mounted yet on the frame that selects the
  /// destination — it is built by the `IndexedStack` this call is about to
  /// switch to — so the open is deferred by a frame rather than dropped.
  void _openTvMyPleyaSection(TvMyPleyaSection section) {
    _selectTab(NavigationTabId.myPleya);
    _tvNav.pushNested(
      TvDestinationId.myPleya,
      tvMyPleyaNestedRoute(
        section,
        librariesKey: _tvLibrariesKey,
        watchlistKey: _tvWatchlistKey,
        collectionsKey: _tvCollectionsKey,
        playlistsKey: _tvPlaylistsKey,
      ),
    );
    _focusContent(restorePreviousFocus: false);
  }

  /// Opens a screen above the active destination's root, with the top
  /// navigation still on screen (hoofdstuk 33's shared shell is binding on all
  /// eight references, "Alle films" included).
  void _openTvNestedRoute(TvDestinationId destination, TvNestedRoute route) {
    _tvNav.activate(destination);
    _tvNav.pushNested(destination, route);
    // The screen is not mounted until the frame this push schedules, so its
    // focus is claimed after it rather than in the same breath.
    _focus.focusContent(
      restorePreviousFocus: false,
      focusDefault: () {
        if (!mounted) return;
        _focusTvNestedRoute();
      },
    );
  }

  /// Opens a content route inside the destination that is already active.
  ///
  /// [_openTvNestedRoute] activates a destination first, because its callers
  /// know which one they mean: "Alle films" belongs to Films, a Mijn
  /// Pleya section to Mijn Pleya. A content route has no such destination of
  /// its own — a detail page opened from a Kijklijst card belongs to Mijn
  /// Pleya, the same page opened from a Films rail belongs to Films — so it
  /// opens where the remote already is, and the lit pill does not move under it.
  Future<Object?> _pushTvContentRoute(TvNestedRoute route) {
    final destination = _tvNav.active;
    // A route over Home's root hides Home the way a push on the profile
    // navigator does (`didPushNext`): the hero stops and the refresh timer
    // pauses, so no reload reorders a rail nobody is looking at.
    if (destination == TvDestinationId.home && _tvNav.activeNestedRoute == null) {
      if (_discoverKey.currentState case final TabVisibilityAware aware) aware.onTabHidden();
    }
    // Await the route that ends up on top: a re-push of the id already there is
    // discarded, and it is that one which will be popped.
    final live = _tvNav.pushNested(destination, route);
    _focus.focusContent(
      restorePreviousFocus: false,
      focusDefault: () {
        if (!mounted) return;
        _focusTvNestedRoute();
      },
    );
    return live.result;
  }

  /// Puts the focus inside the nested route currently on top, once it exists.
  ///
  /// Delegates to [TvNestedSurface], which asks the screen's own
  /// `FocusableTab` first and falls back to the first focusable control in the
  /// route's subtree. The old body did only the first half, against a
  /// `screenKey` that eight of the ten Mijn Pleya sections never attached to
  /// anything — so for those it matched nothing, requested nothing, and the
  /// section opened with the remote on empty space and no way back.
  void _focusTvNestedRoute() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _tvNav.activeNestedRoute?.surfaceKey.currentState?.focusEntry();
    });
  }

  /// "Alles bekijken" from a Films or Series landing (DEC-064, DEC-068).
  ///
  /// A nested route rather than a push on the profile navigator: the landing
  /// underneath stays mounted, so Back returns to the row and the tile it was
  /// left on rather than reloading a projection. A-06c replaced the persistent
  /// bar of hoofdstuk 33.5 and 33.6 on this route with the collapsible one.
  void _openTvCompleteCatalog(TvDestinationId destination) {
    _openTvNestedRoute(
      destination,
      TvNestedRoute(
        id: 'tvCatalog_${destination.name}',
        screenKey: GlobalKey(debugLabel: 'tvCatalog_${destination.name}'),
        // A-06c: the grid takes the whole window, so the bar is only there
        // while it holds the focus. The route is left with Menu.
        topNav: TvTopNavPresentation.collapsible,
        // Hoofdstuk 7.6, register I22/I23. The catalog is the one TV surface
        // that is torn down and rebuilt on a destination switch — every
        // destination *root* stays mounted in the `IndexedStack` and keeps its
        // own place — so its place is read from and written back to the
        // coordinator, which outlives the switch. Read here rather than
        // captured once: the builder runs again on the way back, and by then
        // the map holds what the previous visit reported.
        builder: (context) => destination == TvDestinationId.series
            ? TvSeriesScreen(
                catalogKey: _tvNav.nestedRoutesFor(destination).last.screenKey,
                onManageServers: _manageServers,
                restoreFrom: _tvNav.contentFocusFor(destination),
                onRemember: (place) => _tvNav.rememberContentFocus(destination, place),
                fullBleed: true,
              )
            : TvMoviesScreen(
                catalogKey: _tvNav.nestedRoutesFor(destination).last.screenKey,
                onManageServers: _manageServers,
                restoreFrom: _tvNav.contentFocusFor(destination),
                onRemember: (place) => _tvNav.rememberContentFocus(destination, place),
                fullBleed: true,
              ),
      ),
    );
  }

  /// Back inside a destination (hoofdstuk 7.5 step 2): pop, and put the remote
  /// back on the control that opened the route.
  ///
  /// Doubles as [TvNestedRouteScope.dismiss] (via [TvRootShell.dismissNestedRoute]):
  /// a screen that closes itself — a save button, a media detail's own Back
  /// handler — completes its route with [result] the same way `Navigator.pop`
  /// would have, and gets the same focus restoration a remote-driven Back does.
  bool _popTvNestedRoute([Object? result]) {
    final popped = _tvNav.popNested(result);
    if (popped == null) return false;
    // Back onto Home's root: the TV counterpart of `didPopNext`, so a return
    // from a detail page refreshes like it does on the phone (review I2).
    // Not a re-selection of Home, so hoofdstuk 7.2 does not apply.
    final revealsHome = _tvNav.active == TvDestinationId.home && _tvNav.activeNestedRoute == null;
    if (revealsHome && _currentTab == NavigationTabId.discover) {
      if (_discoverKey.currentState case final TabVisibilityAware aware) aware.onTabShown();
      _onDiscoverBecameVisible();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final key = popped.restoreFocusKey;
      if (key != null && _tvNav.active == TvDestinationId.myPleya) {
        _tvMyPleya?.focusKey(key);
        return;
      }
      final target = popped.restoreTarget;
      if (target != null && _restoreTvFocus(target)) return;
      _focusContent(restorePreviousFocus: true);
    });
    return true;
  }

  /// HERO7: the surface a pop reveals resolves its own stable focus origin,
  /// instead of the shared `contentFocusScope` restoring "whatever it last
  /// remembered" — proven unreliable the moment a route between push and pop
  /// owns its own focus-bearing scope (`MediaDetailScreen`'s related-rail
  /// wipes the ambient history on the way out; see
  /// docs/tvos-fysieke-correctieronde.md HERO7). Tried in the order the stack
  /// actually reveals: a route still underneath first — a detail popped off
  /// the complete catalog leaves the catalog, not the destination root — then
  /// the destination root itself.
  bool _restoreTvFocus(TvFocusRestoreTarget target) {
    final stillNested = _tvNav.activeNestedRoute;
    if (stillNested != null) {
      if (stillNested.screenKey?.currentState case final TvFocusRestoreHost host) {
        return host.restoreTvFocus(target);
      }
      return false;
    }
    if (_screenKeyFor(_currentTab)?.currentState case final TvFocusRestoreHost host) {
      return host.restoreTvFocus(target);
    }
    return false;
  }

  /// Handle library selection from side navigation rail
  void _selectLibrary(String libraryGlobalKey) {
    _selectedLibraryGlobalKey = libraryGlobalKey;
    // Hoofdstuk 6.4's compatibility adapter: on TV the shell selects Mijn
    // Pleya, the Mijn Pleya navigator opens Bibliotheken, and the very same
    // `loadLibraryByKey` receives the very same global key. The central media
    // and library navigation did not have to be rewritten for the new shell.
    if (_isTvShell) {
      _openTvMyPleyaSection(TvMyPleyaSection.libraries);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_tvLibrariesKey.currentState case final LibraryLoadable loadable) {
          loadable.loadLibraryByKey(libraryGlobalKey);
        }
        if (_tvLibrariesKey.currentState case final FocusableTab focusable) {
          focusable.focusActiveTabIfReady();
        }
      });
      return;
    }
    _selectTab(NavigationTabId.libraries);
    // The phone's libraries tab is the picker landing, which opens the library
    // the way a tap on its card does. Without this branch the choice from the
    // quick picker reached nobody there (issue #112).
    if (_isPhone) {
      if (_mobileLibrariesKey.currentState case final LibraryLoadable loadable) {
        loadable.loadLibraryByKey(libraryGlobalKey);
        return;
      }
      // First time the tab is in the stack: its state exists after this frame.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_mobileLibrariesKey.currentState case final LibraryLoadable loadable) {
          loadable.loadLibraryByKey(libraryGlobalKey);
        }
      });
      return;
    }
    // Tell LibrariesScreen to load this library after tab switch
    if (_librariesKey.currentState case final LibraryLoadable loadable) {
      loadable.loadLibraryByKey(libraryGlobalKey);
    }
    if (_librariesKey.currentState case final FocusableTab focusable) {
      focusable.focusActiveTabIfReady();
    }
  }

  void _openSettings() {
    if (PlatformDetector.shouldUseSideNavigation(context)) {
      _selectTab(NavigationTabId.settings);
      _focusContent(restorePreviousFocus: false);
      return;
    }

    Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()));
  }

  /// "Servers beheren" from a screen with nothing reachable (hoofdstuk 14.7).
  ///
  /// On TV Instellingen is its own destination since A-24c, and selecting a
  /// destination deliberately leaves the remote where it is, which here was
  /// on a button that just went offstage: Instellingen showed with the bar
  /// collapsed and no ring anywhere (review 557-I2). So the shell opens
  /// Koppelingen > Servers, the page the button is about, on top of
  /// Instellingen under its collapsible bar, and puts the remote in it. Menu
  /// steps back to Instellingen. Elsewhere it is the settings tab as before.
  void _manageServers() {
    if (!_selectTab(NavigationTabId.settings) || !_isTvShell) return;
    // After the frame that puts Instellingen on screen; review 557-I5 for why
    // the page walks the route itself.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_settingsKey.currentState case final TvSettingsServersEntry entry) {
        entry.openTvServers();
        return;
      }
      unawaited(
        _pushTvContentRoute(
          TvNestedRoute(id: 'tvSettings_servers', builder: (_) => const TvServersPage(), topNav: kTvSettingsTopNav),
        ),
      );
    });
  }

  /// Bibliotheken from anywhere below the shell; on TV `_selectTab` turns it
  /// into the Mijn Pleya section.
  void _openLibraries() => _selectTab(NavigationTabId.libraries);

  void _handleLibrariesScreenSelected(String libraryGlobalKey) {
    if (_selectedLibraryGlobalKey == libraryGlobalKey) return;
    setState(() => _selectedLibraryGlobalKey = libraryGlobalKey);
  }

  void _showLibraryQuickPicker(BuildContext context) {
    if (_isOffline) return;

    final controller = OverlaySheetController.of(context);
    final groupByServer = SettingsService.instanceOrNull?.read(SettingsService.groupLibrariesByServer) ?? false;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.62;

    controller
        .show<String>(
          showDragHandle: true,
          constraints: BoxConstraints(maxHeight: maxHeight),
          builder: (sheetContext) {
            return Consumer2<LibrariesProvider, HiddenLibrariesProvider>(
              builder: (context, librariesProvider, hiddenLibrariesProvider, _) {
                if (!hiddenLibrariesProvider.isInitialized) {
                  return LibraryQuickPickerSheet(
                    libraries: const [],
                    selectedLibraryKey: _selectedLibraryGlobalKey,
                    isLoading: true,
                    groupByServer: groupByServer,
                    emptyMessage: t.libraries.noLibrariesFound,
                    onSelected: (libraryGlobalKey) => controller.close(libraryGlobalKey),
                  );
                }

                final allLibraries = librariesProvider.libraries;
                final hiddenKeys = hiddenLibrariesProvider.hiddenLibraryKeys;
                final visibleLibraries = allLibraries
                    .where((library) => !hiddenKeys.contains(library.globalKey))
                    .toList();
                final emptyMessage = allLibraries.isEmpty
                    ? librariesProvider.errorMessage ?? t.libraries.noLibrariesFound
                    : t.libraries.allLibrariesHidden;

                return LibraryQuickPickerSheet(
                  libraries: visibleLibraries,
                  selectedLibraryKey: _selectedLibraryGlobalKey,
                  isLoading: librariesProvider.isLoading,
                  groupByServer: groupByServer,
                  emptyMessage: emptyMessage,
                  onSelected: (libraryGlobalKey) => controller.close(libraryGlobalKey),
                );
              },
            );
          },
        )
        .then((libraryGlobalKey) {
          if (!mounted || libraryGlobalKey == null) return;
          _selectLibrary(libraryGlobalKey);
        });
  }

  /// Whether the Live TV tab is currently visible
  /// Use the synchronized value so screens list and nav bar always agree.
  /// Updated by _handleLiveTvChanged when the provider notifies.
  bool get _hasLiveTv => _lastHasLiveTv;

  /// Whether the Requests (Jellyseerr/Overseerr) tab is currently visible.
  /// Synchronized value so the screens list and nav bar always agree.
  bool get _hasSeerr => _lastHasSeerr;

  /// Whether there is a kijklijst to show. Gates the Watchlist destination
  /// only; My Pleya exists on mobile regardless, because it also holds
  /// Downloads, Requests and Settings.
  bool get _hasWatchlist => _lastHasWatchlist;

  /// Whether this build renders the mobile shell. Captured at the top of
  /// [build] so the tab list, the screens list and the bottom bar all answer
  /// from the same value instead of each re-reading the layout.
  bool _isMobile = false;

  /// Whether this shell is an iPhone-sized handheld, which is what gives Films
  /// and Series a tab (fase 2, DEC-104). Kept beside [_isMobile] and resolved
  /// in the same place for the same reason: `PlatformDetector.isPhone` needs a
  /// `BuildContext`, and the tab list is built in places that have none.
  bool _isPhone = false;

  /// Get navigation tabs filtered by offline mode
  List<NavigationTab> _getVisibleTabs(bool isOffline) {
    return NavigationTab.getVisibleTabs(
      isOffline: isOffline,
      hasLiveTv: _hasLiveTv,
      hasSeerr: _hasSeerr,
      hasWatchlist: _hasWatchlist,
      isMobile: _isMobile,
      isPhone: _isPhone,
      hasLocalLibrary: _hasLocalLibrary,
    );
  }

  List<NavigationTab> _getBottomNavigationTabs() {
    return mainScreenBottomNavigationTabs(
      visibleTabs: _getVisibleTabs(_isOffline),
      isMobile: _isMobile,
      isPhone: _isPhone,
      isOffline: _isOffline,
      currentTab: _currentTab,
    );
  }

  /// Get the GlobalKey for a given tab.
  GlobalKey? _screenKeyFor(NavigationTabId tab) {
    return switch (tab) {
      NavigationTabId.discover => _discoverKey,
      NavigationTabId.movies => _moviesKey,
      NavigationTabId.series => _seriesKey,
      NavigationTabId.libraries => _librariesKey,
      NavigationTabId.liveTv => _liveTvKey,
      NavigationTabId.search => _searchKey,
      NavigationTabId.requests => null,
      NavigationTabId.downloads => _downloadsKey,
      NavigationTabId.settings => _settingsKey,
      NavigationTabId.watchlist => _watchlistKey,
      NavigationTabId.myPleya => _isTvShell ? _tvMyPleyaKey : _myPleyaKey,
    };
  }

  @override
  Widget build(BuildContext context) {
    final useSideNav = PlatformDetector.shouldUseSideNavigation(context);
    return AutomationScreen(
      id: AutomationIds.screenMain,
      readiness: () => const AutomationReadiness.ready(),
      child: _buildContent(context, useSideNav),
    );
  }

  /// The fase-7 TV root (hoofdstuk 6.2). See [TvRootShell] for why the focus
  /// coordinator's "sidebar" vocabulary is reused rather than renamed.
  Widget _buildTvShell(BuildContext context) {
    return TvRootShell(
      coordinator: _tvNav,
      contentFocus: _tvContentFocus,
      navNodes: _tvNavNodes,
      navFocusScope: _sidebarFocusScope,
      contentFocusScope: _contentFocusScope,
      isNavFocused: _isSidebarFocused,
      profile: context.watch<ActiveProfileProvider?>()?.active,
      onSelectDestination: _selectTvDestination,
      onFocusDestination: _focusTvDestination,
      onFocusContent: _focusContent,
      onFocusNav: _focusSidebar,
      onOpenProfiles: () => unawaited(_openAccountMenuFromShell()),
      onOverlaySheetOpenChanged: _handleOverlaySheetOpenChanged,
      onKeyEvent: _handleTvShellKey,
      selectLibrary: _selectLibrary,
      openSettings: _openSettings,
      openLibraries: _openLibraries,
      dismissNestedRoute: _popTvNestedRoute,
      // OFF-1: same props the rail (line ~2850) and the bottom nav bar's
      // reconnect strip (line ~2897) already get.
      isOfflineMode: _isOffline,
      isReconnecting: _isReconnecting,
      onReconnect: _triggerReconnect,
      child: _buildTickerAwareStack(),
    );
  }

  KeyEventResult _handleTvShellKey(KeyEvent event) {
    // While a sheet is open, closing it is the host's job (hoofdstuk 7.5 step
    // 1). Acting here too made the same press close the sheet *and* move the
    // focus underneath it — the bug the rail shell already carries a comment
    // about.
    if (_isOverlaySheetOpen) return KeyEventResult.ignored;
    final searchResult = _handleSearchShortcut(event);
    if (searchResult == KeyEventResult.handled) return searchResult;
    return _handleBackKey(event);
  }

  /// The ring landed on a destination pill, which switches the page
  /// (DEC-194, besluit Michel 4 november 2026; reverses point 3 of DEC-167).
  ///
  /// The ring memory moves at once; the page follows through [_tvRingSettle]:
  /// a single press switches immediately, a sweep switches on the pill the
  /// ring rests on. Nothing here arms a content-focus intent, so the remote
  /// stays in the bar while the page behind it changes. The avatar and the
  /// reconnect item are not destinations and never get here.
  void _focusTvDestination(TvDestinationId destination) {
    if (_tvBarEntry case (:final target, :final intent) when destination != target && _focus.ownsIntent(intent)) {
      return;
    }
    _tvNav.focusDestination(destination);
    // Cancels anything armed against the page the ring just left: content
    // landing late must not pull the remote out of the bar.
    _tvContentFocus.onDestinationFocused();
    // The ring arriving on the page's own pill (UP from the page, Menu to
    // Home, start-up focus) switches nothing and must not open a window, or
    // the next arrow would wait for it (review 593-I3). Only a move between
    // pills starts or extends a sweep.
    if (destination == _tvNav.active && !_tvRingSettle.isPending) return;
    // With VoiceOver on, every pill switches at once, so the "current
    // section" in its label is true when it is read (review 593-M6).
    final coalesce = !WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.accessibleNavigation;
    _tvRingSettle.ringMoved(coalesce: coalesce);
  }

  /// Puts the page under the ring. Idempotent: `activate` is false when the
  /// page already is the ring's, and `_selectTab` only runs on a real switch
  /// (Home refreshes on every `_selectTab`). The Menu passthrough follows
  /// through `_selectTab`; its service parks an enable while a key is held,
  /// so a held arrow is not released twice (NAV1).
  void _activateTvRingDestination() {
    if (!mounted || !_isTvShell) return;
    final destination = _tvNav.focusedDestination;
    if (_tvNav.activate(destination)) _selectTab(destination.tab, ringFollows: false);
    // The passthrough is held off while a window is open; recompute it once
    // the window has closed, also when the page did not change.
    _updateTvosMenuPassthrough();
  }

  void _focusTvPill(TvDestinationId destination) {
    final node = _tvNavNodes.get(destination.focusKey);
    if (node.canRequestFocus) node.requestFocus();
  }

  /// Select on a pill in the bar.
  ///
  /// With the ring as the page, Select is on the destination you are already
  /// on: hoofdstuk 7.2's "restore where I was", into the content, without a
  /// refresh. Inside a sweep's settle window the switch is made first, so
  /// Select means the same thing however fast the ring got there.
  void _selectTvDestination(TvDestinationId destination) {
    _tvRingSettle.flush();
    final wasActive = _tvNav.active == destination && _currentTab == destination.tab;
    _tvNav.activate(destination);
    // `_selectTab` is *not* a no-op for the tab it is already on: it setStates
    // unconditionally and, for Home, calls `_onDiscoverBecameVisible()` — a
    // network refresh. Hoofdstuk 7.2 is explicit that Select on the destination
    // you are already on "start geen automatische netwerkrefresh", so the guard
    // is here rather than being wished for downstream.
    // The rule itself lives on the authority, not here — see
    // [TvContentFocusAuthority.onDestinationSelected]. This method's job is to
    // change the page; where the remote belongs afterwards is one decision with
    // one owner.
    final intent = _tvContentFocus.onDestinationSelected(wasActive: wasActive);
    if (!wasActive) _selectTab(destination.tab);
    if (intent != null) _focusContent(restorePreviousFocus: true);
  }

  /// Recomputes the bar and, when the active destination just disappeared,
  /// moves to Home (hoofdstuk 19) — or to Mijn Pleya when Home itself is the
  /// one that disappeared (MOC-23a: offline).
  void _syncTvDestinations() {
    if (!_isTvShell) return;
    final resolved = resolveLiveTvCapability(
      remembered: _tvLiveTvRemembered,
      available: _hasLiveTv,
      conclusive: _multiServerProvider?.lastLiveTvCheckWasConclusive ?? false,
    );
    if (resolved.store case final bool store) {
      _tvLiveTvRemembered = store;
      unawaited(store ? TvLiveTvCapabilityStore.remember() : TvLiveTvCapabilityStore.forget());
    }
    final displaced = _tvNav.updateConditions(TvNavConditions(hasLiveTv: resolved.visible, isOffline: _isOffline));
    // Bar bookkeeping, not a user pick: must not clobber the offline tab
    // `_handleOfflineStatusChanged` already chose, or cancel its restore latch.
    if (displaced != null) _selectTab(displaced.tab, isUserInitiated: false);
  }

  /// The Mijn Pleya section a tab maps to on TV, or null when the tab is a
  /// destination in its own right.
  ///
  /// Hoofdstuk 18.2 moved the rail's personal rows inside Mijn Pleya.
  /// Redirecting here rather than leaving them as parallel root tabs is what
  /// keeps one answer to "where am I": without it, `_selectTab(watchlist)`
  /// would show the kijklijst as root content while the bar lit up Mijn Pleya,
  /// and Back would go to the bar instead of to the hub.
  static TvMyPleyaSection? _tvSectionForTab(NavigationTabId tab) => switch (tab) {
    NavigationTabId.libraries => TvMyPleyaSection.libraries,
    NavigationTabId.watchlist => TvMyPleyaSection.watchlist,
    NavigationTabId.requests => TvMyPleyaSection.requests,
    NavigationTabId.downloads => TvMyPleyaSection.downloads,
    // Settings is a destination of its own since A-24c, not a Mijn Pleya
    // section, so `_selectTab(settings)` selects it in the bar.
    _ => null,
  };

  Widget _buildContent(BuildContext context, bool useSideNav) {
    // Fase 7: TV gets its own root. Checked before [useSideNav] because a TV is
    // also a "should use side navigation" surface — it was one until this fase
    // — and the two branches must never both be able to run (hoofdstuk 6.2:
    // one root navigation authority, never a rail and a bar at once).
    if (_isTvShell) return _buildTvShell(context);

    if (useSideNav) {
      return SettingValueBuilder<bool>(
        pref: SettingsService.alwaysKeepSidebarOpen,
        builder: (context, alwaysExpanded, _) {
          final targetContentOffset = _sideNavigationWidth(context, alwaysExpanded: alwaysExpanded);
          final reservedContentOffset = alwaysExpanded
              ? SideNavigationRailState.expandedWidth
              : SideNavigationRailState.collapsedWidthForContext(context);

          return OverlaySheetHost(
            onOpenChanged: _handleOverlaySheetOpenChanged,
            // canPop:false blocks the system route-pop (matching the old inert
            // PopScope). The dpad/key back chain (content → top tabs → sidebar →
            // home) is owned entirely by the key path below; there is NO
            // onSystemBack because a pure popRoute must not short-circuit that
            // chain to home. The host still closes an open sheet on system back.
            canPop: false,
            child: Focus(
              onKeyEvent: (node, event) {
                // While a sheet is open, closing it (and refocusing escaped
                // nav keys) is the host's fallback handler's job. Acting here
                // too made the same back press close the sheet AND jump focus
                // to the sidebar underneath it.
                if (_isOverlaySheetOpen) return KeyEventResult.ignored;
                final fullscreenResult = _handleFullscreenShortcut(event);
                if (fullscreenResult == KeyEventResult.handled) return fullscreenResult;
                final searchResult = _handleSearchShortcut(event);
                if (searchResult == KeyEventResult.handled) return searchResult;
                return _handleBackKey(event);
              },
              child: TweenAnimationBuilder<double>(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                tween: Tween<double>(end: targetContentOffset),
                child: FocusScope(
                  node: _contentFocusScope,
                  // No autofocus - we control focus programmatically to prevent
                  // autofocus from stealing focus back after setState() rebuilds
                  child: _buildTickerAwareStack(),
                ),
                builder: (context, contentLeftPadding, contentChild) {
                  return LayoutBuilder(
                    builder: (context, constraints) {
                      final viewportWidth = constraints.maxWidth;
                      // Layout from the tween END value: deriving it from the
                      // animated value changed MainScreenFocusScope every tick
                      // of the sidebar expansion, rebuilding every dependent
                      // (the whole TV content tree) per frame. The slide is a
                      // paint-only translate on the content below instead.
                      final contentLayout = mainScreenSideNavigationContentLayout(
                        viewportWidth: viewportWidth,
                        currentSideNavigationWidth: targetContentOffset,
                        reservedSideNavigationWidth: reservedContentOffset,
                      );
                      return MainScreenFocusScope(
                        focusSidebar: _focusSidebar,
                        focusContent: _focusContent,
                        isSidebarFocused: _isSidebarFocused,
                        sideNavigationWidth: targetContentOffset,
                        reservedSideNavigationWidth: reservedContentOffset,
                        foregroundLeft: contentLayout.left,
                        foregroundWidth: contentLayout.width,
                        viewportWidth: viewportWidth,
                        selectLibrary: _selectLibrary,
                        openSettings: _openSettings,
                        openLibraries: _openLibraries,
                        child: SideNavigationScope(
                          child: Stack(
                            clipBehavior: Clip.hardEdge,
                            children: [
                              Positioned.fill(child: ColoredBox(color: Theme.of(context).scaffoldBackgroundColor)),
                              Positioned(
                                top: 0,
                                bottom: 0,
                                left: contentLayout.left,
                                width: contentLayout.width,
                                // Duration/curve of this tween must stay in
                                // sync with SideNavigationBleedBuilder, which
                                // counter-animates viewport-pinned overlays.
                                child: Transform.translate(
                                  offset: Offset(contentLeftPadding - targetContentOffset, 0),
                                  child: contentChild!,
                                ),
                              ),
                              Positioned(
                                top: 0,
                                bottom: 0,
                                left: 0,
                                child: FocusScope(
                                  node: _sidebarFocusScope,
                                  child: SideNavigationRail(
                                    key: _sideNavKey,
                                    selectedTab: _currentTab,
                                    selectedLibraryKey: _selectedLibraryGlobalKey,
                                    isOfflineMode: _isOffline,
                                    isSidebarFocused: _isSidebarFocused,
                                    alwaysExpanded: alwaysExpanded,
                                    isReconnecting: _isReconnecting,
                                    onInteractionExpandedChanged: _handleSidebarInteractionExpandedChanged,
                                    onDestinationSelected: (tab) {
                                      final restorePreviousFocus = tab == _currentTab;
                                      _selectTab(tab);
                                      _focusContent(restorePreviousFocus: restorePreviousFocus);
                                    },
                                    onLibrarySelected: (key) {
                                      _selectLibrary(key);
                                      _focusContent(restorePreviousFocus: false);
                                    },
                                    onNavigateToContent: _focusContent,
                                    onReconnect: _triggerReconnect,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          );
        },
      );
    }

    return OverlaySheetHost(
      onOpenChanged: _handleOverlaySheetOpenChanged,
      // Host owns sheet + system back; onSystemBack mirrors the old PopScope
      // (go to home tab, then press-back-twice to exit).
      canPop: false,
      onSystemBack: () {
        if (BackKeyCoordinator.consumeIfHandled()) return;
        // Back while Big P is out parks him (ignored while a card waits).
        final bigP = context.read<BigPMobileSession?>();
        if (bigP?.stage == BigPStage.out) return bigP!.park();
        _handleMainBack();
      },
      child: ScaffoldMessenger(
        key: ProfileNavigationScope.of(context).mainScaffoldMessengerKey,
        child: MobileMainScaffold(
          body: _buildTickerAwareStack(),
          // Hides itself without a Big P session (V4: iPhone and iPad only).
          overlay: const BigPMobileHost(),
          // Reconnect bar when offline
          reconnectStrip: _isOffline
              ? Material(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  child: InkWell(
                    onTap: _isReconnecting ? null : _triggerReconnect,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      child: Row(
                        mainAxisAlignment: .center,
                        children: [
                          if (_isReconnecting)
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            )
                          else
                            Icon(Symbols.wifi_rounded, size: 18, color: Theme.of(context).colorScheme.primary),
                          const SizedBox(width: 8),
                          Text(
                            t.common.reconnect,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: .w500,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : null,
          tabBar: SettingValueBuilder<bool>(
            pref: SettingsService.showNavBarLabels,
            builder: (context, showNavBarLabels, _) {
              final hideLabels = !showNavBarLabels;
              final tabs = _getBottomNavigationTabs();
              final projected = mainScreenSelectedBarTab(
                currentTab: _currentTab,
                isOffline: _isOffline,
                barTabs: tabs.map((tab) => tab.id).toList(),
                searchOrigin: _searchOpenedFromTab,
              );
              final selectedIndex = tabs.indexWhere((tab) => tab.id == projected);

              // The one place the bar's presentation is decided, the same shape as
              // the Home boundary in `discover_screen.dart`: one `PlatformDetector`
              // call here, an explicit value passed down, and no platform check
              // inside the destinations. Fase 1 was an iPhone phase and this bar is
              // shared with the iPad, so the iPad keeps the presentation it had
              // before fase 1 (DEC-103).
              final presentation = PlatformDetector.isPhone(context)
                  ? TabBarPresentation.unified2026
                  : TabBarPresentation.classic;
              final isUnified = presentation == TabBarPresentation.unified2026;

              return NavigationBarTheme(
                data: NavigationBarTheme.of(context).copyWith(height: hideLabels ? 56 : null),
                child: MobileTabBar(
                  tabs: tabs,
                  currentIndex: selectedIndex,
                  onDestinationSelected: (i) {
                    if (i < 0 || i >= tabs.length) return;
                    // Part of the fase-1 presentation, so it stays on the phone
                    // side: the iPad's bar behaves exactly as it did before fase 1.
                    if (isUnified && tabs[i].id != _currentTab) Haptics.light();
                    if (tabs[i].id == _currentTab) scrollTabToTop(_destinationStackKey, _currentIndex);
                    _selectTab(tabs[i].id);
                  },
                  hideLabels: hideLabels,
                  presentation: presentation,
                  onLibraryLongPress: _showLibraryQuickPicker,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
