/// The PIN in front of managing a profile (owner decision, 25 December 2026):
/// a profile with a PIN is only changed or deleted after that PIN, and a Plex
/// account is only signed out after the PIN of its admin, if there is one.
///
/// Opening a profile is not managing it: being inside a protected profile does
/// not skip the question here.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../connection/connection.dart';
import '../connection/connection_registry.dart';
import '../i18n/strings.g.dart';
import '../screens/profile/pin_entry_dialog.dart';
import '../services/plex_auth_service.dart';
import '../utils/snackbar_helper.dart';
import 'active_profile_provider.dart';
import 'plex_home_service.dart';
import 'plex_home_switch.dart';
import 'plex_reauth.dart';
import 'profile.dart';
import 'profile_connection_registry.dart';
import 'profile_registry.dart';

/// Proof that whoever is at the device may manage [profileId]. Only this file
/// hands one out, so a flow that takes a pass cannot be reached without asking.
///
/// It lapses when the app leaves the screen or another profile becomes active:
/// whoever is there next is asked again.
class ProfileManagePass {
  ProfileManagePass._(this.profileId, this._openedBy) : _absences = _Absences.count;

  @visibleForTesting
  ProfileManagePass.forTesting(this.profileId, {this._openedBy}) : _absences = _Absences.count;

  final String profileId;
  final String? _openedBy;
  final int _absences;

  bool _holds(BuildContext context) => _absences == _Absences.count && _openedBy == _activeId(context);
}

/// Counts how often the app left the screen, from the first pass on.
class _Absences with WidgetsBindingObserver {
  static _Absences? _observer;
  static int _count = 0;

  static int get count {
    if (_observer == null) WidgetsBinding.instance.addObserver(_observer = _Absences());
    return _count;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) _count++;
  }
}

String? _activeId(BuildContext context) => context.read<ActiveProfileProvider?>()?.active?.id;

/// The last proof per profile, and per account for its admin. Only the check
/// right before a write reads it; opening a page or a flow always asks.
final Map<String, ProfileManagePass> _given = {};

String _adminKey(PlexAccountConnection account) => 'admin of ${account.id}';

ProfileManagePass _give(BuildContext context, String key) => _given[key] = ProfileManagePass._(key, _activeId(context));

bool _stillGiven(BuildContext context, String key) => _given[key]?._holds(context) ?? false;

/// One question at a time: a second press while a PIN dialog is open or
/// plex.tv is still answering does nothing. A page that went away while it was
/// asking no longer counts, because its dialog may never answer.
BuildContext? _asking;

Future<bool> _askOnce(BuildContext context, Future<bool> Function() ask) async {
  if (_asking?.mounted ?? false) return false;
  _asking = context;
  try {
    return await ask();
  } finally {
    if (identical(_asking, context)) _asking = null;
  }
}

/// Asks the PIN of [profile] if it has one. Null when the user backed out, or
/// when nobody could check the PIN; the latter says so on screen.
Future<ProfileManagePass?> requestProfileManagePass(BuildContext context, Profile profile) async {
  final ok = await _askOnce(context, () => _provePin(context, profile));
  return ok && context.mounted ? _give(context, profile.id) : null;
}

/// [pass] while it holds, otherwise a new one after asking again. For right
/// before a write: the page or question in front of it can have been left open.
Future<ProfileManagePass?> currentProfileManagePass(
  BuildContext context,
  Profile profile,
  ProfileManagePass? pass,
) async {
  if (pass != null && pass.profileId == profile.id && pass._holds(context)) return pass;
  return requestProfileManagePass(context, profile);
}

/// Whether what a flow is about to write to [profile] may still be written: at
/// once while the proof it was opened with holds, otherwise after asking again.
Future<bool> mayStillManageProfile(BuildContext context, Profile? profile) async =>
    profile == null ||
    !profile.isPinProtected ||
    _stillGiven(context, profile.id) ||
    await mayManageProfile(context, profile);

/// Whoever just made [profile] chose its PIN, so its first connection does not
/// ask for it.
void profileJustCreated(BuildContext context, Profile profile) => _give(context, profile.id);

/// [requestProfileManagePass] for the settings pages that add to or take from
/// the active profile. Without an active profile there is nothing to protect.
Future<bool> mayManageProfile(BuildContext context, Profile? profile) async =>
    profile == null || await requestProfileManagePass(context, profile) != null;

/// Asks the PIN of every protected profile that holds [connection], for a
/// change or removal that touches all of them at once. [except] was asked
/// already. [stillHeld] is for right before the write: it only asks who has no
/// proof any more.
Future<bool> mayChangeConnectionEverywhere(
  BuildContext context,
  Connection connection, {
  required List<Profile> profiles,
  String? except,
  bool stillHeld = false,
}) async {
  final rows = await context.read<ProfileConnectionRegistry>().listForConnection(connection.id);
  final holders = {for (final row in rows) row.profileId};
  for (final profile in profiles) {
    if (profile.id == except || !holders.contains(profile.id) || !profile.isPinProtected) continue;
    if (!context.mounted) return false;
    if (stillHeld && _stillGiven(context, profile.id)) continue;
    if (await requestProfileManagePass(context, profile) == null) return false;
  }
  return true;
}

/// Whether [account] may be signed out, which takes every Home profile of it
/// away: after its admin's PIN, if the admin has one. [stillHeld] as in
/// [mayChangeConnectionEverywhere].
Future<bool> maySignOutPlexAccount(
  BuildContext context,
  PlexAccountConnection account, {
  bool stillHeld = false,
}) async {
  final users = context.read<PlexHomeService>().current[account.id] ?? const [];
  final admin = users.where((u) => u.admin).firstOrNull;
  if (admin == null) {
    // Nobody to ask. Without any PIN in the Home there is nothing to protect.
    if (!users.any((u) => u.protected)) return true;
    showErrorSnackBar(context, t.profiles.failedToVerifyPin);
    return false;
  }
  if (!admin.protected) return true;
  if (stillHeld && _stillGiven(context, _adminKey(account))) return true;
  final ok = await _askOnce(
    context,
    () => _provePlexPin(context, account: account, homeUserUuid: admin.uuid, displayName: admin.displayName),
  );
  if (!ok || !context.mounted) return false;
  _give(context, _adminKey(account));
  return true;
}

Future<bool> _provePin(BuildContext context, Profile profile) async {
  final profiles = context.read<ProfileRegistry>();
  if (profile.isPlexHome) {
    if (!profile.plexProtected) return true;
    final parentId = profile.parentConnectionId;
    final uuid = profile.plexHomeUserUuid;
    final account = parentId == null ? null : await context.read<ConnectionRegistry>().getPlexAccount(parentId);
    if (!context.mounted) return false;
    if (account == null || uuid == null) {
      showErrorSnackBar(context, t.profiles.failedToVerifyPin);
      return false;
    }
    return _provePlexPin(context, account: account, homeUserUuid: uuid, displayName: profile.displayName);
  }
  if (!profile.isLocal) return true;

  // The row and not the caller's copy: a page can be older than the last PIN.
  final stored = await profiles.get(profile.id) ?? profile;
  final hash = stored.pinHash;
  if (hash == null || hash.isEmpty) return true;
  String? error;
  while (context.mounted) {
    final pin = await showPinEntryDialog(context, stored.displayName, errorMessage: error);
    if (pin == null) return false;
    if (verifyPin(pin, hash)) return context.mounted;
    error = t.profiles.incorrectPinTryAgain;
  }
  return false;
}

/// plex.tv checks the PIN; the token it answers with is not used. The value
/// kept for offline use never counts here.
Future<bool> _provePlexPin(
  BuildContext context, {
  required PlexAccountConnection account,
  required String homeUserUuid,
  required String displayName,
}) async {
  final pinProofs = context.read<ProfileConnectionRegistry>().plexPinProofs;
  final auth = await PlexAuthService.create();
  try {
    final result = await switchPlexHomeUserWithPin(
      auth: auth,
      accountToken: account.accountToken,
      homeUserUuid: homeUserUuid,
      requiresPin: true,
      promptForPin: ({String? errorMessage}) async =>
          context.mounted ? await showPinEntryDialog(context, displayName, errorMessage: errorMessage) : null,
      pinProofs: pinProofs,
      connectionId: account.id,
    );
    if (!context.mounted) return false;
    if (result.succeeded) return true;
    if (result.status == PlexHomeSwitchStatus.unreachable) {
      showErrorSnackBar(context, t.profiles.plexPinNeedsInternet);
    } else if (result.status == PlexHomeSwitchStatus.signInExpired) {
      await offerPlexSignIn(context, account);
    } else if (result.status == PlexHomeSwitchStatus.failed) {
      showErrorSnackBar(context, t.profiles.failedToVerifyPin);
    }
    return false;
  } finally {
    auth.dispose();
  }
}
