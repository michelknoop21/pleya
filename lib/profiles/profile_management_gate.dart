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
import 'plex_home_service.dart';
import 'plex_home_switch.dart';
import 'profile.dart';
import 'profile_connection_registry.dart';
import 'profile_registry.dart';

/// Proof that whoever is at the device may manage [profileId]. Only this file
/// hands one out, so a flow that takes a pass cannot be reached without asking.
class ProfileManagePass {
  const ProfileManagePass._(this.profileId);

  @visibleForTesting
  const ProfileManagePass.forTesting(this.profileId);

  final String profileId;
}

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
  return ok ? ProfileManagePass._(profile.id) : null;
}

/// [requestProfileManagePass] for the settings pages that add to or take from
/// the active profile. Without an active profile there is nothing to protect.
Future<bool> mayManageProfile(BuildContext context, Profile? profile) async =>
    profile == null || await requestProfileManagePass(context, profile) != null;

/// Asks the PIN of every protected profile that holds [connection], for a
/// removal that takes it from all of them at once.
Future<bool> mayRemoveConnectionEverywhere(
  BuildContext context,
  Connection connection, {
  required List<Profile> profiles,
}) async {
  final rows = await context.read<ProfileConnectionRegistry>().listForConnection(connection.id);
  final holders = {for (final row in rows) row.profileId};
  for (final profile in profiles) {
    if (!holders.contains(profile.id) || !profile.isPinProtected) continue;
    if (!context.mounted || await requestProfileManagePass(context, profile) == null) return false;
  }
  return true;
}

/// Whether [account] may be signed out, which takes every Home profile of it
/// away: after its admin's PIN, if the admin has one.
Future<bool> maySignOutPlexAccount(BuildContext context, PlexAccountConnection account) async {
  final users = context.read<PlexHomeService>().current[account.id] ?? const [];
  final admin = users.where((u) => u.admin).firstOrNull;
  if (admin == null) {
    // Nobody to ask. Without any PIN in the Home there is nothing to protect.
    if (!users.any((u) => u.protected)) return true;
    showErrorSnackBar(context, t.profiles.failedToVerifyPin);
    return false;
  }
  if (!admin.protected) return true;
  return _askOnce(
    context,
    () => _provePlexPin(context, account: account, homeUserUuid: admin.uuid, displayName: admin.displayName),
  );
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
    } else if (result.status == PlexHomeSwitchStatus.failed) {
      showErrorSnackBar(context, t.profiles.failedToVerifyPin);
    }
    return false;
  } finally {
    auth.dispose();
  }
}
