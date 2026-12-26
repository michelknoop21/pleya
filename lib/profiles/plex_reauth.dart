import 'package:flutter/material.dart';

import '../connection/connection.dart';
import '../i18n/strings.g.dart';
import '../screens/settings/add_plex_account_screen.dart';
import '../utils/dialogs.dart';
import '../widgets/settings/settings_studio_theme.dart';

/// Opens the sign-in that renews [account] and nothing else. It asks no PIN:
/// signing in to that same account is the proof, and it opens no profile.
Future<void> openPlexSignInAgain(BuildContext context, PlexAccountConnection account) =>
    Navigator.of(context).push<bool>(settingsStudioRoute<bool>(context, (_) => AddPlexAccountScreen(renew: account)));

/// Says that plex.tv no longer accepts the sign-in of [account], and offers to
/// sign in again.
Future<void> offerPlexSignIn(BuildContext context, PlexAccountConnection account) async {
  final signIn = await showConfirmDialog(
    context,
    title: t.profiles.plexSignInExpiredTitle,
    message: t.profiles.plexSignInExpiredMessage(account: account.displayLabel),
    confirmText: t.connections.signInAgain,
  );
  if (signIn && context.mounted) await openPlexSignInAgain(context, account);
}
