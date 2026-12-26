import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../automation/automation_ids.dart';
import '../../automation/automation_node.dart';
import '../../connection/connection_registry.dart';
import '../../focus/focusable_wrapper.dart';
import '../../focus/key_event_utils.dart';
import '../../i18n/strings.g.dart';
import '../../media/media_backend.dart';
import '../../mixins/mounted_set_state_mixin.dart';
import '../../profiles/active_profile_binder.dart';
import '../../profiles/active_profile_provider.dart';
import '../../profiles/plex_home_service.dart';
import '../../profiles/profile.dart';
import '../../profiles/profile_activation.dart';
import '../../profiles/profile_avatar.dart';
import '../../profiles/profile_connection.dart';
import '../../profiles/profile_connection_registry.dart';
import '../../profiles/profile_management_gate.dart';
import '../../profiles/profile_registry.dart';
import '../../profiles/profiles_view.dart';
import '../../services/app_exit_service.dart';
import '../../services/storage_service.dart';
import '../../theme/mono_shapes.dart';
import '../../theme/mono_tokens.dart';
import '../../utils/app_logger.dart';
import '../../utils/dialogs.dart';
import '../../utils/platform_detector.dart';
import '../../utils/snackbar_helper.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_menu.dart';
import '../../widgets/backend_badge.dart';
import '../../widgets/focusable_popup_menu_button.dart';
import '../../widgets/focused_scroll_scaffold.dart';
import '../../widgets/pleya_wordmark.dart';
import '../../widgets/profile_switching_overlay.dart';
import '../libraries/state_messages.dart';
import '../auth_screen.dart';
import '../tv/tv_profile_gate.dart';
import 'add_local_profile_screen.dart';
import 'profile_delete_flow.dart';
import 'profile_detail_screen.dart';

/// Flat picker showing every [Profile] in the system — Plex Home users
/// auto-surfaced from connected accounts, plus user-created locals.
///
/// Each tile shows avatar, name, an Active badge for the current profile,
/// and one backend chip per connection bound to the profile (parent Plex
/// account + any borrowed connections for Plex Home users).
class ProfileSwitchScreen extends StatefulWidget {
  final bool requireSelection;

  /// PROF1: the in-app switch on TV draws the launch gate's composition
  /// (mockup 21) without its contract. Back closes this route; only
  /// [requireSelection] turns Back into leaving the app.
  final bool presentAsGate;

  /// The app started, or came back, without servers. A profile then opens
  /// without waiting for one (see [switchProfileFromUi]).
  final bool offline;

  const ProfileSwitchScreen({
    super.key,
    this.requireSelection = false,
    this.presentAsGate = false,
    this.offline = false,
  });

  static final ValueNotifier<bool> _gateOpen = ValueNotifier(false);

  /// Whether a chooser that must be answered is on screen. Nothing behind it
  /// may start, and a second one would ask the same thing twice.
  static ValueListenable<bool> get gateOpen => _gateOpen;

  /// The chooser in its launch form: it cannot be dismissed, only answered.
  static Route<bool> gateRoute({bool offline = false}) =>
      _ProfileGateRoute(builder: (_) => ProfileSwitchScreen(requireSelection: true, offline: offline));

  /// Leaves every page above the session, because they were opened by a profile
  /// that is gone, and shows the chooser. A chooser that is already waiting
  /// underneath (management opened from the launch) is the one to return to.
  static void returnToGate(NavigatorState root) {
    if (!root.mounted) return;
    var waiting = false;
    root.popUntil((route) {
      waiting = route is _ProfileGateRoute;
      return waiting || route.isFirst;
    });
    if (!waiting) unawaited(root.push(gateRoute()));
  }

  @override
  State<ProfileSwitchScreen> createState() => _ProfileSwitchScreenState();
}

/// The route of the chooser's launch form. The route and not the widget keeps
/// [ProfileSwitchScreen.gateOpen]: it is there from the push, before the first
/// frame, and gone at the pop, before the exit transition.
class _ProfileGateRoute extends MaterialPageRoute<bool> {
  _ProfileGateRoute({required super.builder});

  static final Set<_ProfileGateRoute> _open = {};

  /// Set by the chooser once a profile is active. Until then a pop from
  /// anywhere else leaves it standing; replacing or removing it still works,
  /// for the sign-in screen after the last account is gone. A `popUntil` on the
  /// root navigator has to stop here, or it never returns;
  /// [ProfileSwitchScreen.returnToGate] does.
  bool answered = false;

  @override
  bool didPop(bool? result) => answered && super.didPop(result);

  @override
  void install() {
    super.install();
    _open.add(this);
    ProfileSwitchScreen._gateOpen.value = true;
  }

  void _close() {
    if (_open.remove(this)) ProfileSwitchScreen._gateOpen.value = _open.isNotEmpty;
  }

  @override
  void didComplete(bool? result) {
    super.didComplete(result);
    _close();
  }

  @override
  void dispose() {
    _close();
    super.dispose();
  }
}

class _ProfileSwitchScreenState extends State<ProfileSwitchScreen> with MountedSetStateMixin {
  bool _allowPop = false;
  final Map<String, FocusNode> _profileFocusNodes = {};
  final Map<String, FocusNode> _profileMenuFocusNodes = {};
  final Map<String, GlobalKey<AppMenuButtonState<_TileAction>>> _profileMenuKeys = {};
  bool _focusRequested = false;
  bool _switching = false;

  /// The profile [_switchTo] is activating, for the loading overlay.
  Profile? _switchingTo;
  bool _reportedStalledStream = false;
  Stream<ProfilesView>? _viewStream;
  StorageService? _viewStreamStorage;
  StorageService? _storage;
  Future<StorageService>? _storageFuture;

  /// A first snapshot that never arrives — or one that keeps disagreeing with
  /// [ActiveProfileProvider] — stops being "still loading" after this and
  /// becomes a reported failure. Without the deadline a silent input is an
  /// endless spinner, and under `requireSelection` there is nothing to press
  /// but quit. Long enough that the ordinary settle (and the microsecond gap
  /// after deleting the last profile) never trips it.
  static const _settleDeadline = Duration(seconds: 5);
  Timer? _settleTimer;
  bool _settleDeadlinePassed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ensureViewStream();
    if (_storage == null) {
      unawaited(
        (_storageFuture ??= StorageService.getInstance()).then((s) {
          setStateIfMounted(() => _storage = s);
        }),
      );
    }
  }

  void _ensureViewStream() {
    if (_viewStream != null && identical(_viewStreamStorage, _storage)) return;
    _viewStreamStorage = _storage;
    _viewStream = watchProfilesView(
      profiles: context.read<ProfileRegistry>(),
      profileConnections: context.read<ProfileConnectionRegistry>(),
      connections: context.read<ConnectionRegistry>(),
      plexHome: context.read<PlexHomeService>(),
      storage: _storage,
    );
    _settleTimer?.cancel();
    _settleTimer = null;
    _settleDeadlinePassed = false;
    _armSettleDeadline();
  }

  /// Start the clock on an unsettled picker. No-op while one is already
  /// running or the deadline has already been declared.
  void _armSettleDeadline() {
    if (_settleTimer != null || _settleDeadlinePassed) return;
    _settleTimer = Timer(_settleDeadline, () {
      setStateIfMounted(() => _settleDeadlinePassed = true);
    });
  }

  /// The picker settled on something real: stop the deadline and re-arm both
  /// it and the diagnostic log, so a later stall is caught and reported too.
  void _markSettled() {
    _settleTimer?.cancel();
    _settleTimer = null;
    _settleDeadlinePassed = false;
    _reportedStalledStream = false;
  }

  /// Drop the current combined stream and subscribe to a fresh one. The old
  /// subscription is cancelled by [StreamBuilder] when the stream identity
  /// changes, which also re-runs the initial queries behind each input.
  void _reloadProfiles() {
    setState(() {
      _viewStream = null;
      _viewStreamStorage = null;
      _reportedStalledStream = false;
    });
  }

  @override
  void dispose() {
    _settleTimer?.cancel();
    for (final node in _profileFocusNodes.values) {
      node.dispose();
    }
    for (final node in _profileMenuFocusNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _ensureViewStream();
    return PopScope(
      canPop: !widget.requireSelection || _allowPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && widget.requireSelection) {
          unawaited(AppExitService.requestExit());
        }
      },
      child: StreamBuilder<ProfilesView>(
        stream: _viewStream,
        builder: (context, snapshot) {
          final view = snapshot.data ?? ProfilesView.empty;
          _pruneProfileFocusResources(view.profiles.map((p) => p.id).toSet());
          // `context.select` only rebuilds when the selected value actually
          // changes. `context.watch` would rebuild on every provider
          // notification — combined with the stream, that doubles the
          // build cost on each profile-switch.
          final activeId = context.select<ActiveProfileProvider, String?>((p) => p.activeId);
          final knownProfileCount = context.select<ActiveProfileProvider, int>((p) => p.profiles.length);

          // Loading, empty and broken are three different things. Without the
          // split they all render as "no profiles available", permanently and
          // without feedback — and `watchProfilesView` stays silent until all
          // four of its inputs have produced a value, so "not loaded yet" can
          // last forever if one of them stalls.
          //
          // An empty stream while [ActiveProfileProvider] knows about profiles
          // counts as unsettled too: the two track the same registries through
          // separate subscriptions, so they disagree for a moment after e.g.
          // deleting the last profile. Only a disagreement that outlives
          // [_settleDeadline] is a real failure.
          final contradictsProvider = view.profiles.isEmpty && knownProfileCount > 0;
          final unsettled = !snapshot.hasData || contradictsProvider;
          if (snapshot.hasError || (unsettled && _settleDeadlinePassed)) {
            if (!_reportedStalledStream) {
              _reportedStalledStream = true;
              appLogger.w(
                'Profile picker could not load profiles',
                error: switch (snapshot) {
                  _ when snapshot.hasError => snapshot.error,
                  _ when snapshot.hasData => 'stream reported 0 profiles while provider holds $knownProfileCount',
                  _ => 'no snapshot within ${_settleDeadline.inSeconds}s',
                },
                stackTrace: snapshot.stackTrace,
              );
            }
            return _wrapWithOverlay(
              _buildStatusScaffold(
                ErrorStateWidget(
                  message: t.states.errorTitle,
                  icon: Symbols.person_off_rounded,
                  onRetry: _reloadProfiles,
                  retryLabel: t.common.retry,
                ),
              ),
            );
          }
          if (unsettled) {
            _armSettleDeadline();
            return _wrapWithOverlay(_buildStatusScaffold(const Center(child: CircularProgressIndicator())));
          }
          _markSettled();

          // Launch gate: Netflix "Who's watching?" avatar grid. The in-app
          // manage flow keeps the detailed list (with per-profile menus).
          if ((widget.requireSelection || widget.presentAsGate) && view.profiles.isNotEmpty) {
            return _wrapWithOverlay(_buildSelectionGate(view, activeId));
          }

          return _wrapWithOverlay(
            FocusedScrollScaffold(
              title: Text(t.screens.switchProfile),
              automaticallyImplyLeading: !widget.requireSelection,
              onBackPressed: widget.requireSelection ? () => unawaited(AppExitService.requestExit()) : null,
              slivers: [
                if (view.profiles.isEmpty)
                  // The add button lives *inside* the empty state. As its own
                  // sliver it sat below a viewport-filling SliverFillRemaining,
                  // i.e. under the fold: on TV the initial focus scrolled it
                  // into view, but desktop starts in pointer mode and nothing
                  // does — so the screen looked blank until any arrow key.
                  //
                  // `hasScrollBody: false` keeps the block centred when there
                  // is room and lets the sliver grow (and scroll) when there
                  // isn't — a short landscape viewport or a large text scale
                  // would otherwise overflow, since the child cannot scroll.
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyStateWidget(
                      message: t.messages.noProfilesAvailable,
                      subtitle: t.messages.contactAdminForProfiles,
                      icon: Symbols.person_off_rounded,
                      onAction: _switching ? null : _addLocalProfile,
                      actionLabel: t.profiles.addPleyaProfile,
                      actionIcon: Symbols.person_add_rounded,
                    ),
                  )
                else ...[
                  ..._buildSections(view, activeId),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    sliver: SliverToBoxAdapter(
                      child: FocusableWrapper(
                        disableScale: true,
                        focusShapeBorder: MonoShapes.cta,
                        descendantsAreFocusable: false,
                        onSelect: _switching ? null : _addLocalProfile,
                        child: OutlinedButton.icon(
                          onPressed: _switching ? null : _addLocalProfile,
                          icon: const AppIcon(Symbols.person_add_rounded, fill: 1),
                          label: Text(t.profiles.addPleyaProfile),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  /// Every branch of [build] shares the switching overlay.
  Widget _wrapWithOverlay(Widget child) {
    return Stack(
      children: [
        child,
        if (_switching) ProfileSwitchingOverlay(onCancel: _cancelProfileSwitch, profile: _switchingTo),
      ],
    );
  }

  /// Loading / error shell: same chrome (and same back-exits-the-app
  /// behaviour under `requireSelection`) as the populated list.
  Widget _buildStatusScaffold(Widget body) {
    return FocusedScrollScaffold(
      title: Text(t.screens.switchProfile),
      automaticallyImplyLeading: !widget.requireSelection,
      onBackPressed: widget.requireSelection ? () => unawaited(AppExitService.requestExit()) : null,
      slivers: [SliverFillRemaining(child: body)],
    );
  }

  FocusNode _profileFocusNode(Profile profile) {
    return _profileFocusNodes.putIfAbsent(profile.id, () => FocusNode(debugLabel: 'ProfileTile:${profile.id}'));
  }

  FocusNode _profileMenuFocusNode(Profile profile) {
    return _profileMenuFocusNodes.putIfAbsent(profile.id, () => FocusNode(debugLabel: 'ProfileActions:${profile.id}'));
  }

  GlobalKey<AppMenuButtonState<_TileAction>> _profileMenuKey(Profile profile) {
    return _profileMenuKeys.putIfAbsent(profile.id, () => GlobalKey<AppMenuButtonState<_TileAction>>());
  }

  void _pruneProfileFocusResources(Set<String> activeIds) {
    for (final id in _profileFocusNodes.keys.toList()) {
      if (!activeIds.contains(id)) {
        _profileFocusNodes.remove(id)?.dispose();
      }
    }
    for (final id in _profileMenuFocusNodes.keys.toList()) {
      if (!activeIds.contains(id)) {
        _profileMenuFocusNodes.remove(id)?.dispose();
      }
    }
    for (final id in _profileMenuKeys.keys.toList()) {
      if (!activeIds.contains(id)) {
        _profileMenuKeys.remove(id);
      }
    }
  }

  void _openProfileMenu(Profile profile) {
    _profileMenuKeys[profile.id]?.currentState?.showButtonMenu();
  }

  List<Widget> _buildSections(ProfilesView view, String? activeId) {
    return [_profileList(view.profiles, view, activeId, autofocusFirst: true)];
  }

  /// Netflix "Who's watching?" gate: centered display-font title, a wrap of
  /// large rounded avatars (name below, white ring on hover/focus), and a
  /// ghost "Manage profiles" button. Selection-only — no per-tile menus.
  ///
  /// MOC-21 ("beeld"): tvOS gets its own composition, [TvProfileGate], built
  /// from real TV focus primitives instead of the mouse/touch-oriented
  /// `FocusableActionDetector` below. Desktop and mobile are untouched.
  Widget _buildSelectionGate(ProfilesView view, String? activeId) {
    if (PlatformDetector.isTV()) {
      final gate = TvProfileGate(
        profiles: view.profiles,
        activeId: activeId,
        switching: _switching,
        focusNodeFor: _profileFocusNode,
        onSelect: _switchTo,
        onManageProfiles: _openManageProfiles,
      );
      if (widget.requireSelection) return gate;
      // PROF1: in the app Menu reaches this screen as a key, not as a system
      // Back, and the gate has no scaffold that pops on it the way the list's
      // FocusedScrollScaffold does.
      return Focus(
        canRequestFocus: false,
        onKeyEvent: (_, event) => handleBackKeyNavigation(context, event),
        child: gate,
      );
    }
    final theme = Theme.of(context);
    // A-09, northstar 16 (DEC-090): on an iPhone the gate carries the lockup
    // above the title, squircle tiles and a Toevoegen tile. The iPad keeps its
    // existing presentation (DEC-103), and desktop and Android have no
    // northstar, so they keep the circle tiles without the lockup or the add
    // tile.
    final phone = PlatformDetector.isIPhone(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Center(
        child: SingleChildScrollView(
          // Northstar 16 sits the block a little above the centre.
          padding: phone
              ? const EdgeInsets.fromLTRB(24, 48, 24, 96)
              : const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (phone) ...[
                PleyaWordmark(height: 34, letteringColor: theme.colorScheme.onSurface),
                const SizedBox(height: 56),
              ],
              Text(
                // Northstar 16 says "Wie kijkt er?" on one line; tvOS and the
                // iPad keep the shared key mockup 21 chose.
                phone ? t.screens.whoIsWatchingPhone : t.screens.whoIsWatching,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontFamily: 'ArchivoBlack',
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                ),
              ),
              SizedBox(height: phone ? 32 : 40),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 26,
                runSpacing: phone ? 28 : 26,
                children: [
                  for (var i = 0; i < view.profiles.length; i++)
                    AutomationNode(
                      id: AutomationIds.profileTile,
                      instance: '$i',
                      role: 'grid.item',
                      focusNode: _profileFocusNode(view.profiles[i]),
                      state: () => {'name': view.profiles[i].displayName, 'active': view.profiles[i].id == activeId},
                      child: _GateTile(
                        profile: view.profiles[i],
                        autofocus: i == 0,
                        focusNode: _profileFocusNode(view.profiles[i]),
                        squircle: phone,
                        onSelect: _switching ? null : () => _switchTo(view.profiles[i]),
                      ),
                    ),
                  // The same add flow the management list offers, so the gate
                  // gains no capability the Manage button did not already give.
                  if (phone) _GateAddTile(onSelect: _switching ? null : _addLocalProfile),
                ],
              ),
              SizedBox(height: phone ? 48 : 40),
              OutlinedButton(
                onPressed: _switching ? null : () => _openManageProfiles(),
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                  side: BorderSide(color: theme.colorScheme.onSurface.withValues(alpha: phone ? 0.3 : 0.5)),
                  // Northstar 16 draws a compact pill of about 189x37 pt.
                  padding: phone
                      ? const EdgeInsets.symmetric(horizontal: 20, vertical: 8)
                      : const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  minimumSize: phone ? const Size(0, 37) : null,
                ),
                child: Text(
                  t.screens.manageProfiles.toUpperCase(),
                  style: phone
                      ? const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.2,
                        )
                      : const TextStyle(letterSpacing: 1.5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Opens the full profile-management list (the non-selection variant).
  void _openManageProfiles() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ProfileSwitchScreen()));
  }

  SliverList _profileList(List<Profile> profiles, ProfilesView view, String? activeId, {required bool autofocusFirst}) {
    return SliverList(
      delegate: SliverChildBuilderDelegate((context, index) {
        final profile = profiles[index];
        final isActive = profile.id == activeId;
        final isFirstSelectable = autofocusFirst && index == 0;
        final profileFocusNode = _profileFocusNode(profile);
        final menuFocusNode = _profileMenuFocusNode(profile);
        final menuKey = _profileMenuKey(profile);
        final onManage = !widget.requireSelection ? () => _manageProfile(profile) : null;
        final onDelete = profile.isLocal && !widget.requireSelection ? () => _deleteProfile(profile) : null;
        final onSignOut = profile.isPlexHome && profile.parentConnectionId != null && !widget.requireSelection
            ? () => _signOutPlexAccount(profile)
            : null;
        final hasMenu = onManage != null || onDelete != null || onSignOut != null;

        if (isFirstSelectable && !_focusRequested) {
          _focusRequested = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) profileFocusNode.requestFocus();
          });
        }

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: FocusableWrapper(
            autofocus: isFirstSelectable,
            focusNode: profileFocusNode,
            disableScale: true,
            automationId: AutomationIds.profileTile,
            automationInstance: '$index',
            automationRole: 'grid.item',
            automationState: () => {'name': profile.displayName, 'active': isActive},
            enableLongPress: hasMenu,
            onLongPress: hasMenu ? () => _openProfileMenu(profile) : null,
            onNavigateRight: hasMenu ? () => menuFocusNode.requestFocus() : null,
            onSelect: _switching || (isActive && !widget.requireSelection) ? null : () => _switchTo(profile),
            child: Card(
              child: _ProfileTile(
                profile: profile,
                isActive: isActive && !widget.requireSelection,
                chips: _chipsFor(profile, view),
                onTap: () => _switchTo(profile),
                // Manage available for any profile — adding/removing
                // borrowed connections is supported on plex_home too. Delete
                // stays local-only (Plex Home users are owned by Plex).
                onManage: onManage,
                onDelete: onDelete,
                onSignOut: onSignOut,
                menuFocusNode: menuFocusNode,
                menuKey: menuKey,
                onMenuNavigateLeft: () => profileFocusNode.requestFocus(),
                index: index,
              ),
            ),
          ),
        );
      }, childCount: profiles.length),
    );
  }

  Future<void> _manageProfile(Profile profile) async {
    final pass = await requestProfileManagePass(context, profile);
    if (pass == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProfileDetailScreen(profile: profile, pass: pass),
      ),
    );
  }

  /// Drop the parent Plex account [profile] hangs off — same effect as
  /// "Forget account" elsewhere in Plex apps. The connection's join rows
  /// cascade away (FK on connection_id), [PlexHomeService]'s
  /// `_onChange` listener evicts the cached home users + shadow profile
  /// rows, and a binder rebind clears the runtime client. Plex doesn't
  /// expose a single-session revoke endpoint we can rely on, so we don't
  /// touch the server side — the user can revoke via plex.tv if they want.
  Future<void> _signOutPlexAccount(Profile profile) async {
    final parentId = profile.parentConnectionId;
    if (parentId == null) return;
    final connRegistry = context.read<ConnectionRegistry>();
    final parent = await connRegistry.getPlexAccount(parentId);
    if (parent == null || !mounted) return;
    if (!await maySignOutPlexAccount(context, parent) || !mounted) return;

    final confirmed = await showDeleteConfirmation(
      context,
      title: t.profiles.signOutPlexTitle,
      message: t.profiles.signOutPlexMessage(displayName: parent.displayLabel),
      confirmText: t.profiles.signOut,
    );
    if (!confirmed || !mounted) return;
    if (!await maySignOutPlexAccount(context, parent, stillHeld: true) || !mounted) return;

    final active = context.read<ActiveProfileProvider>();
    final activeProfile = active.active;
    final wasActiveAccount = activeProfile?.parentConnectionId == parentId;
    final binder = context.read<ActiveProfileBinder>();
    final navigator = Navigator.of(context, rootNavigator: true);

    try {
      await connRegistry.remove(parentId);
      final noConnectionsLeft = (await connRegistry.list()).isEmpty;
      if (noConnectionsLeft) {
        await active.clearActiveProfile();
        unawaited(binder.rebindActive());
        if (navigator.mounted) {
          unawaited(navigator.pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const AuthScreen()), (_) => false));
        }
        return;
      }
      // If the active virtual profile belonged to the removed account, make
      // the storage state explicit instead of relying on provider fallback, and
      // let the user choose who comes next.
      if (wasActiveAccount) {
        await active.clearActiveProfile();
        unawaited(binder.rebindActive());
        ProfileSwitchScreen.returnToGate(navigator);
      } else {
        // Active profile stayed the same, but borrowed rows for this account
        // may have cascaded away.
        unawaited(binder.rebindActive());
      }
      if (!mounted) return;
      showSuccessSnackBar(context, t.profiles.signedOutPlex);
    } catch (e, st) {
      appLogger.w('Plex sign-out failed for $parentId', error: e, stackTrace: st);
      if (mounted) {
        showErrorSnackBar(context, t.profiles.signOutFailed);
      }
    }
  }

  Future<void> _deleteProfile(Profile profile) async {
    final pass = await requestProfileManagePass(context, profile);
    if (pass == null || !mounted) return;
    await confirmAndDeleteProfile(
      context,
      profile: profile,
      pass: pass,
      title: t.profiles.deleteThisProfileTitle,
      message: t.profiles.deleteThisProfileMessage(displayName: profile.displayName),
    );
  }

  List<_ChipData> _chipsFor(Profile profile, ProfilesView view) {
    final chips = <_ChipData>[];
    // Plex Home profiles implicitly own their parent Plex connection (no
    // join-table row), so prepend it before any borrowed connections.
    if (profile.isPlexHome) {
      final parentId = profile.parentConnectionId;
      if (parentId != null) {
        final conn = view.connectionsById[parentId];
        if (conn != null) chips.add(_ChipData(backend: conn.backend, isEmby: conn.isEmby, label: conn.displayLabel));
      }
    }
    final pcs = visibleProfileConnections(
      profile,
      view.connectionsByProfile[profile.id] ?? const <ProfileConnection>[],
    );
    for (final pc in pcs) {
      final conn = view.connectionsById[pc.connectionId];
      if (conn != null) chips.add(_ChipData(backend: conn.backend, isEmby: conn.isEmby, label: conn.displayLabel));
    }
    return chips;
  }

  Future<void> _addLocalProfile() async {
    await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const AddLocalProfileScreen()));
  }

  /// Drop the blocking overlay and return to profile selection. The rebind
  /// keeps running; `_switchTo`'s finally block is a no-op by then.
  void _cancelProfileSwitch() {
    setStateIfMounted(() => _switching = false);
  }

  Future<void> _switchTo(Profile profile) async {
    if (_switching) return;
    setState(() {
      _switching = true;
      _switchingTo = profile;
    });
    try {
      final navigator = Navigator.of(context, rootNavigator: true);
      final switched = await switchProfileFromUi(context, profile, offline: widget.offline);
      // The app can come back from the background meanwhile, with the launch
      // chooser on top: that one is to be answered, not closed from here.
      if (!mounted || !switched || ModalRoute.of(context)?.isCurrent != true) return;
      if (widget.requireSelection) {
        setState(() => _allowPop = true);
        if (ModalRoute.of(context) case final _ProfileGateRoute gate) gate.answered = true;
      }
      navigator.pop(true);
    } finally {
      setStateIfMounted(() {
        _switching = false;
        _switchingTo = null;
      });
    }
  }
}

/// Netflix "Who's watching?" grid tile: large rounded avatar with the name
/// below and a white ring on hover/focus.
class _GateTile extends StatefulWidget {
  final Profile profile;
  final bool autofocus;
  final FocusNode focusNode;
  final VoidCallback? onSelect;

  /// Northstar 16 draws the iPhone tiles as squircles; every other non-TV
  /// form factor keeps the circle avatar.
  final bool squircle;

  const _GateTile({
    required this.profile,
    required this.autofocus,
    required this.focusNode,
    this.squircle = false,
    this.onSelect,
  });

  @override
  State<_GateTile> createState() => _GateTileState();
}

class _GateTileState extends State<_GateTile> {
  bool _hovering = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final highlight = _hovering || _focused;
    final squircle = widget.squircle;
    final avatarSize = squircle ? _gateSquircleSize : 120.0;
    // Northstar 16 draws the iPhone names in full ink; onSurface is that ink
    // in the dark theme and stays readable in the light one.
    final labelColor = squircle
        ? theme.colorScheme.onSurface
        : highlight
        ? Colors.white
        : theme.colorScheme.onSurface.withValues(alpha: 0.6);
    return FocusableActionDetector(
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      mouseCursor: SystemMouseCursors.click,
      onShowHoverHighlight: (v) => setState(() => _hovering = v),
      onShowFocusHighlight: (v) => setState(() => _focused = v),
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            widget.onSelect?.call();
            return null;
          },
        ),
      },
      child: GestureDetector(
        onTap: widget.onSelect,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (squircle)
              // The focus ring is painted over the tile, so the squircle keeps
              // its full size and lines up with the Toevoegen tile.
              AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: avatarSize,
                height: avatarSize,
                foregroundDecoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(_gateSquircleRadius),
                  border: Border.all(color: highlight ? Colors.white : Colors.transparent, width: 3),
                ),
                child: Stack(
                  children: [
                    ProfileAvatar(
                      profile: widget.profile,
                      size: avatarSize,
                      showLockBadge: false,
                      shape: ProfileAvatarShape.roundedSquare,
                      borderRadius: _gateSquircleRadius,
                    ),
                    if (widget.profile.isPinProtected)
                      const Positioned(right: _gateLockInset, bottom: _gateLockInset, child: _GateLockDot()),
                  ],
                ),
              )
            else
              AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: avatarSize,
                height: avatarSize,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: highlight ? Colors.white : Colors.transparent, width: 3),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: ProfileAvatar(profile: widget.profile, size: avatarSize),
                ),
              ),
            SizedBox(height: squircle ? 10 : 12),
            SizedBox(
              // On the iPhone the label is no wider than the tile, so the
              // Wrap's spacing is the visible gap between the tiles.
              width: squircle ? avatarSize : avatarSize + 20,
              child: Text(
                widget.profile.displayName,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: labelColor, fontSize: squircle ? 17 : 15),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Size and corner radius of the iPhone gate's squircle tiles (northstar 16:
/// 124 pt tiles 26 pt apart on a 393 pt screen).
const double _gateSquircleSize = 124;
const double _gateSquircleRadius = 16;

/// Northstar 16's PIN marker: a 22 pt amber dot 8 pt inside the tile's
/// bottom-right corner, with an outlined lock.
const double _gateLockInset = 8;

class _GateLockDot extends StatelessWidget {
  const _GateLockDot();

  static const double size = 22;

  @override
  Widget build(BuildContext context) {
    final amber = Theme.of(context).extension<MonoTokens>()?.accentAlt ?? const Color(0xFFFFB020);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        // The northstar's dot reads as the brand amber at 44% over black.
        color: Color.alphaBlend(amber.withValues(alpha: 0.44), Colors.black),
        shape: BoxShape.circle,
      ),
      child: const AppIcon(Symbols.lock_rounded, fill: 0, size: 13, color: Colors.white),
    );
  }
}

/// Northstar 16's Toevoegen tile: a dashed squircle with a plus, the same size
/// as a profile tile, opening the add-profile flow of the management list.
class _GateAddTile extends StatefulWidget {
  final VoidCallback? onSelect;

  const _GateAddTile({this.onSelect});

  @override
  State<_GateAddTile> createState() => _GateAddTileState();
}

class _GateAddTileState extends State<_GateAddTile> {
  bool _hovering = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final highlight = _hovering || _focused;
    const tileSize = _gateSquircleSize;
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    return Semantics(
      button: true,
      enabled: widget.onSelect != null,
      label: t.profiles.add,
      excludeSemantics: true,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onShowHoverHighlight: (v) => setState(() => _hovering = v),
        onShowFocusHighlight: (v) => setState(() => _focused = v),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onSelect?.call();
              return null;
            },
          ),
        },
        child: GestureDetector(
          onTap: widget.onSelect,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: tileSize,
                height: tileSize,
                child: CustomPaint(
                  painter: _DashedRoundedRectPainter(
                    color: highlight ? Colors.white : muted,
                    radius: _gateSquircleRadius,
                    strokeWidth: highlight ? 3 : 1.5,
                  ),
                  child: Center(child: AppIcon(Symbols.add_rounded, size: 40, color: highlight ? Colors.white : muted)),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: tileSize,
                child: Text(
                  t.profiles.add,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: highlight ? Colors.white : muted, fontSize: 17),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashedRoundedRectPainter extends CustomPainter {
  final Color color;
  final double radius;
  final double strokeWidth;

  const _DashedRoundedRectPainter({required this.color, required this.radius, required this.strokeWidth});

  static const double _dash = 6;
  static const double _gap = 5;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    final inset = strokeWidth / 2;
    final outline = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(inset, inset, size.width - strokeWidth, size.height - strokeWidth),
          Radius.circular(radius),
        ),
      );
    for (final metric in outline.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(metric.extractPath(distance, distance + _dash), paint);
        distance += _dash + _gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRoundedRectPainter old) =>
      old.color != color || old.radius != radius || old.strokeWidth != strokeWidth;
}

class _ProfileTile extends StatelessWidget {
  final Profile profile;
  final bool isActive;
  final List<_ChipData> chips;
  final VoidCallback onTap;
  final VoidCallback? onManage;
  final VoidCallback? onDelete;
  final VoidCallback? onSignOut;
  final FocusNode menuFocusNode;
  final GlobalKey<AppMenuButtonState<_TileAction>> menuKey;
  final VoidCallback onMenuNavigateLeft;
  final int index;

  const _ProfileTile({
    required this.profile,
    required this.isActive,
    required this.chips,
    required this.onTap,
    this.onManage,
    this.onDelete,
    this.onSignOut,
    required this.menuFocusNode,
    required this.menuKey,
    required this.onMenuNavigateLeft,
    required this.index,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasMenu = onManage != null || onDelete != null || onSignOut != null;
    return InkWell(
      onTap: isActive ? null : onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            ProfileAvatar(profile: profile, size: 44),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: .start,
                mainAxisSize: .min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(profile.displayName, style: theme.textTheme.titleMedium, overflow: .ellipsis),
                      ),
                      if (isActive) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            t.profiles.active,
                            style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onPrimaryContainer),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  _ConnectionChips(chips: chips),
                ],
              ),
            ),
            if (hasMenu)
              AutomationNode(
                id: AutomationIds.profileMenu,
                instance: '$index',
                role: 'button',
                focusNode: menuFocusNode,
                child: _ProfileActionsButton(
                  menuKey: menuKey,
                  focusNode: menuFocusNode,
                  onNavigateLeft: onMenuNavigateLeft,
                  onSelected: _handleAction,
                  actions: [
                    if (onManage != null) _TileAction.manage,
                    if (onDelete != null) _TileAction.delete,
                    if (onSignOut != null) _TileAction.signOut,
                  ],
                ),
              )
            else if (!isActive)
              const Padding(padding: .only(left: 8), child: AppIcon(Symbols.chevron_right_rounded, fill: 1)),
          ],
        ),
      ),
    );
  }

  void _handleAction(_TileAction action) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      switch (action) {
        case _TileAction.manage:
          onManage?.call();
          break;
        case _TileAction.delete:
          onDelete?.call();
          break;
        case _TileAction.signOut:
          onSignOut?.call();
          break;
      }
    });
  }
}

class _ProfileActionsButton extends StatelessWidget {
  final GlobalKey<AppMenuButtonState<_TileAction>> menuKey;
  final FocusNode focusNode;
  final VoidCallback onNavigateLeft;
  final ValueChanged<_TileAction> onSelected;
  final List<_TileAction> actions;

  const _ProfileActionsButton({
    required this.menuKey,
    required this.focusNode,
    required this.onNavigateLeft,
    required this.onSelected,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) {
    return FocusablePopupMenuButton<_TileAction>(
      menuKey: menuKey,
      focusNode: focusNode,
      semanticLabel: t.profiles.manage,
      onNavigateLeft: onNavigateLeft,
      icon: const AppIcon(Symbols.more_vert_rounded, fill: 1),
      tooltip: t.profiles.manage,
      onSelected: onSelected,
      itemBuilder: (_) => [
        for (final action in actions)
          AppMenuItem(
            value: action,
            label: action.label,
            automationId: AutomationIds.profileMenuAction,
            automationInstance: action.automationInstance,
          ),
      ],
    );
  }
}

extension _TileActionLabel on _TileAction {
  String get label {
    return switch (this) {
      _TileAction.manage => t.profiles.manage,
      _TileAction.delete => t.profiles.delete,
      _TileAction.signOut => t.profiles.signOut,
    };
  }

  String get automationInstance => switch (this) {
    _TileAction.manage => 'manage',
    _TileAction.delete => 'delete',
    _TileAction.signOut => 'sign_out',
  };
}

enum _TileAction { manage, delete, signOut }

class _ConnectionChips extends StatelessWidget {
  final List<_ChipData> chips;

  const _ConnectionChips({required this.chips});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (chips.isEmpty) {
      return Text(t.profiles.noConnections, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error));
    }
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: [
        for (final c in chips)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              mainAxisSize: .min,
              children: [
                BackendBadge(backend: c.backend, isEmby: c.isEmby, size: 12),
                const SizedBox(width: 4),
                Text(c.label, style: theme.textTheme.labelSmall),
              ],
            ),
          ),
      ],
    );
  }
}

class _ChipData {
  final MediaBackend backend;
  final bool isEmby;
  final String label;
  const _ChipData({required this.backend, this.isEmby = false, required this.label});
}
