import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pleya/widgets/app_icon.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../connection/connection.dart';
import '../../connection/connection_registry.dart';
import '../../focus/focusable_button.dart';
import '../../i18n/strings.g.dart';
import '../../navigation/close_own_page.dart';
import '../../profiles/active_profile_binder.dart';
import '../../profiles/active_profile_provider.dart';
import '../../profiles/plex_home_service.dart';
import '../../profiles/profile.dart';
import '../../profiles/profile_connection.dart';
import '../../profiles/profile_connection_registry.dart';
import '../../profiles/profile_management_gate.dart';
import '../../services/plex_auth_service.dart';
import '../../utils/app_logger.dart';
import '../../utils/log_redaction_manager.dart';
import '../../media/media_backend.dart';
import '../../widgets/backend_badge.dart';
import '../../widgets/focused_scroll_scaffold.dart';
import '../auth/plex_pin_auth_flow.dart';
import '../profile/borrow_connection_screen.dart';
import 'async_form_state_mixin.dart';
import 'connection_persistence.dart';
import '../profile/profile_switch_screen.dart';
import '../../widgets/settings/settings_studio_theme.dart';

/// Whether [profile] already reaches the account behind [connectionId]:
/// as a Plex Home profile of that account, or through one of its stored
/// profile connections in [pcs].
bool profileAlreadyUsesConnection(Profile profile, String connectionId, Iterable<ProfileConnection> pcs) =>
    profile.parentConnectionId == connectionId ||
    pcs.any((pc) => pc.profileId == profile.id && pc.connectionId == connectionId);

/// Add a Plex account to the [ConnectionRegistry].
///
/// Hands off the PIN/QR/polling UI to [PlexPinAuthFlow]; this screen owns
/// the post-token-received flow: build the [PlexAccountConnection], guard
/// against duplicates, register with the live [MultiServerManager], and
/// either pop with success or route into [BorrowConnectionScreen] for the
/// passed-in profile.
///
/// When [targetProfile] is provided, after a successful sign-in the user
/// is routed into [BorrowConnectionScreen] for that target so they can
/// pick which Home user from the new account to attach to the profile.
class AddPlexAccountScreen extends StatefulWidget {
  /// When set, after sign-in route into the borrow flow for this profile.
  /// The new account's Home users surface globally either way; the borrow
  /// step is what creates the [ProfileConnection] row that grants this
  /// profile access to one of them.
  final Profile? targetProfile;

  /// When set, this page only renews the sign-in of that account. Any other
  /// account is turned away, compared by the id plex.tv gave it and never by
  /// name, and nothing on this device changes.
  final PlexAccountConnection? renew;

  /// Lets a widget test answer for plex.tv. Production uses
  /// [PlexAuthService.create].
  @visibleForTesting
  final Future<PlexAuthService> Function()? authServiceFactory;

  const AddPlexAccountScreen({super.key, this.targetProfile, this.renew, this.authServiceFactory});

  @override
  State<AddPlexAccountScreen> createState() => _AddPlexAccountScreenState();
}

class _OtherAccount implements Exception {
  const _OtherAccount();
}

class _AddPlexAccountScreenState extends State<AddPlexAccountScreen> with AsyncFormStateMixin {
  Future<void> _onTokenReceived(String token) =>
      widget.renew == null ? _onNewAccount(token) : _onRenewed(token, widget.renew!);

  /// [renew]: the row keeps its id, profiles and PINs on file; only the
  /// sign-in and what comes with it is replaced.
  Future<void> _onRenewed(String token, PlexAccountConnection account) async {
    final connections = context.read<ConnectionRegistry>();
    final plexHome = context.read<PlexHomeService>();
    final completed = await runAsync<bool>(
      () async {
        final auth = await (widget.authServiceFactory ?? PlexAuthService.create)();
        try {
          final info = await auth.getUserInfo(token);
          final uuid = (info['uuid'] as String?)?.trim() ?? '';
          if (uuid.isEmpty || uuid != account.accountUuid) {
            await _dropToken(auth, connections, plexHome, token, uuid);
            throw const _OtherAccount();
          }
          final servers = await auth.fetchServers(token);
          final stored = await connections.getPlexAccount(account.id);
          if (!mounted || stored == null) return false;
          final renewed = PlexAccountConnection(
            id: stored.id,
            accountToken: token,
            clientIdentifier: auth.clientIdentifier,
            accountLabel: stored.accountLabel,
            servers: servers,
            createdAt: stored.createdAt,
            lastAuthenticatedAt: DateTime.now(),
          );
          await connections.updateIfExists(renewed);
          await plexHome.refresh(renewed);
          if (!mounted) return false;
          // Behind a chooser nobody has been let in yet, so nothing is bound.
          if (!ProfileSwitchScreen.gateOpen.value) await _rebindActiveIfUses(renewed.id);
          if (!mounted) return false;
          closeOwnPage(context, true);
          return true;
        } finally {
          auth.dispose();
        }
      },
      errorMapper: (e) => switch (e) {
        _OtherAccount() => t.profiles.plexSignInOtherAccount(account: account.displayLabel),
        _ => t.addServer.failedToRegisterAccount,
      },
    );
    // The reason is on this page already; a thrown one would add a second.
    if (completed != true && errorText == null) setErrorText(t.addServer.failedToRegisterAccount);
  }

  /// Signs a sign-in that is not going to be used out again, unless this device
  /// already uses that account.
  Future<void> _dropToken(
    PlexAuthService auth,
    ConnectionRegistry connections,
    PlexHomeService plexHome,
    String token,
    String uuid,
  ) async {
    LogRedactionManager.registerToken(token);
    try {
      final held = await connections.mayHoldPlexAccount(
        token: token,
        accountUuid: uuid.isEmpty ? null : uuid,
        homeUserUuids: plexHome.userUuids,
      );
      if (!held) await auth.signOut(token);
    } catch (e) {
      appLogger.w('Plex sign-out of an unused sign-in failed (${e.runtimeType})');
    }
  }

  Future<void> _onNewAccount(String token) async {
    var givenUp = false;
    final completed = await runAsync<bool>(
      () async {
        // Pull the account label first so the row is human-readable. Falls
        // back to "Plex" when the user info call fails (rare; e.g. token
        // works but plex.tv is rate-limiting).
        String accountLabel = 'Plex';
        // Account UUID from plex.tv — this is what makes multi-account work.
        // The clientIdentifier is per-device (same for every Plex account on
        // this install), so keying connection.id off it would collapse two
        // different Plex accounts into the same row. Falls back to the
        // client identifier only if the user-info call fails outright;
        // re-signing into the same account will then upsert the legacy row.
        String accountUuid = '';
        final auth = await (widget.authServiceFactory ?? PlexAuthService.create)();
        try {
          try {
            final info = await auth.getUserInfo(token);
            accountLabel = (info['username'] as String?) ?? (info['email'] as String?) ?? 'Plex';
            final uuid = (info['uuid'] as String?)?.trim();
            if (uuid != null && uuid.isNotEmpty) accountUuid = uuid;
          } catch (e) {
            appLogger.d('getUserInfo after add-account failed (using fallback): $e');
          }

          final servers = await auth.fetchServers(token);
          if (!mounted) return false;

          final connection = PlexAccountConnection(
            id: 'plex.${accountUuid.isNotEmpty ? accountUuid : auth.clientIdentifier}',
            accountToken: token,
            clientIdentifier: auth.clientIdentifier,
            accountLabel: accountLabel,
            servers: servers,
            createdAt: DateTime.now(),
            lastAuthenticatedAt: DateTime.now(),
          );

          final target = widget.targetProfile;
          final changes = target ?? context.read<ActiveProfileProvider>().active;
          final connections = context.read<ConnectionRegistry>();
          final plexHome = context.read<PlexHomeService>();
          if (!await mayStillManageProfile(context, changes) || !mounted) {
            givenUp = true;
            await _dropToken(auth, connections, plexHome, token, accountUuid);
            return false;
          }
          // Persist the registry row. Binding is deliberately left to
          // ActiveProfileBinder below (global reauth) or the borrow flow
          // (profile-scoped add) so we never put the raw account token into
          // the active runtime session.
          await persistAndBindConnection(
            context: context,
            connection: connection,
            bindToProfile: null,
            addToManager: null,
          );

          if (!mounted) return false;
          // Live-fetch the new account's Home users into [PlexHomeService]'s
          // cache so the picker immediately surfaces them as virtual profiles.
          // Must be awaited before pushing the borrow screen — that screen
          // reads `activeProvider.profiles` once in initState (no reactive
          // subscription), so navigating before the home users land yields
          // an empty candidate list. Errors are swallowed inside
          // `_fetchAndCache`; await is safe.
          await context.read<PlexHomeService>().refresh(connection);

          if (!mounted) return false;
          // A target that already owns this account (signing in again from
          // its own Home profile) has nothing to borrow: the borrow screen
          // filters every Home user of an owned account out, which used to
          // leave an empty page and then a false "failed to register" error.
          final targetOwnsAccount =
              target != null &&
              profileAlreadyUsesConnection(
                target,
                connection.id,
                await context.read<ProfileConnectionRegistry>().listForProfile(target.id),
              );
          if (!mounted) return false;
          if (target != null && !targetOwnsAccount) {
            final borrowed = await Navigator.of(context).push<bool>(
              settingsStudioRoute(context, (_) => BorrowConnectionScreen(targetProfile: target, popOnSuccess: true)),
            );
            if (!mounted) return borrowed == true;
            if (borrowed == true) {
              closeOwnPage(context, true);
              return true;
            }
            throw StateError(t.addServer.failedToRegisterAccount);
          }
          await _rebindActiveIfUses(connection.id);
          if (!mounted) return false;
          closeOwnPage(context, true);
          return true;
        } finally {
          auth.dispose();
        }
      },
      errorMapper: (e) {
        appLogger.e('Failed to register Plex account', error: e);
        return t.addServer.failedToRegisterAccount;
      },
    );
    if (mounted && completed != true && !givenUp) {
      throw StateError(errorText ?? t.addServer.failedToRegisterAccount);
    }
  }

  Future<void> _rebindActiveIfUses(String connectionId) async {
    final activeProvider = context.read<ActiveProfileProvider>();
    await activeProvider.initialize();
    if (!mounted) return;

    final active = activeProvider.active;
    if (active == null) return;
    final pcs = await context.read<ProfileConnectionRegistry>().listForProfile(active.id);
    if (!mounted || !profileAlreadyUsesConnection(active, connectionId, pcs)) return;
    await context.read<ActiveProfileBinder>().rebindActive();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Read here: the last sign-out can run while this page is being disposed.
    final connections = context.read<ConnectionRegistry>();
    final plexHome = context.read<PlexHomeService?>();
    return FocusedScrollScaffold(
      title: Text(widget.renew == null ? t.addServer.addPlexTitle : t.connections.signInAgain),
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisSize: .min,
                  crossAxisAlignment: .stretch,
                  children: [
                    if (widget.renew case final account?) ...[
                      Text(
                        t.profiles.plexSignInAgainAs(account: account.displayLabel),
                        style: theme.textTheme.bodyMedium,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 24),
                    ],
                    PlexPinAuthFlow(
                      onTokenReceived: _onTokenReceived,
                      authServiceFactory: widget.authServiceFactory,
                      mayHoldAccount: (token, accountUuid) => connections.mayHoldPlexAccount(
                        token: token,
                        accountUuid: accountUuid,
                        homeUserUuids: plexHome?.userUuids ?? const {},
                      ),
                      initialButtonsBuilder: (context, browser, qr, busy, clearError) => Column(
                        mainAxisSize: .min,
                        crossAxisAlignment: .stretch,
                        children: [
                          FocusableButton(
                            onPressed: busy || this.busy ? null : browser,
                            child: FilledButton.icon(
                              onPressed: busy || this.busy ? null : browser,
                              icon: const BackendBadge(backend: MediaBackend.plex, size: 18),
                              label: Text(t.auth.signInWithPlex),
                            ),
                          ),
                          const SizedBox(height: 12),
                          FocusableButton(
                            onPressed: busy || this.busy ? null : qr,
                            child: OutlinedButton.icon(
                              onPressed: busy || this.busy ? null : qr,
                              icon: const AppIcon(Symbols.qr_code_rounded, fill: 1),
                              label: Text(t.auth.showQRCode),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (errorText != null) ...[
                      const SizedBox(height: 16),
                      Text(
                        errorText!,
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
