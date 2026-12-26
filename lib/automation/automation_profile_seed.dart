import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../main.dart' show rootNavigatorKey;
import '../profiles/active_profile_provider.dart';
import '../profiles/profile.dart';
import '../profiles/profile_connection.dart';
import '../profiles/profile_connection_registry.dart';
import '../profiles/profile_registry.dart';

/// `POST /v1/profiles/seed` body: `{"display_name": "...", "pin": "1234"}` (PIN optional).
///
/// Adds a second local profile that borrows every connection of the active
/// profile (see [seededBorrowRows]), and leaves the active profile active. It is the state a viewer
/// reaches through Profiel toevoegen plus Verbinding lenen, without typing a
/// name on the Apple TV keyboard: what a profile-scope scenario needs is two
/// profiles on the same server, not another proof of the add-profile form.
///
/// Runs after `/v1/signin`, so the active profile and its connection exist.
/// Reads the root navigator's context: every registry used here is provided
/// above the profile session.
Future<Map<String, Object?>> handleAutomationSeedProfile(Map<String, Object?> body) async {
  final name = (body['display_name'] as String?)?.trim() ?? '';
  if (name.isEmpty) return {'ok': false, 'error': 'display_name is required'};

  final pin = body['pin'];
  if (pin != null && (pin is! String || !RegExp(r'^[0-9]{4}$').hasMatch(pin))) {
    return {'ok': false, 'error': 'pin must be four digits'};
  }

  final context = rootNavigatorKey.currentContext;
  if (context == null || !context.mounted) {
    return {'ok': false, 'error': 'no root context available yet — the app has not finished booting'};
  }
  final active = context.read<ActiveProfileProvider>().active;
  if (active == null) return {'ok': false, 'error': 'no active profile to borrow from — sign in first'};
  final profileConnections = context.read<ProfileConnectionRegistry>();
  final profiles = context.read<ProfileRegistry>();

  final borrowed = await profileConnections.listForProfile(active.id);
  if (borrowed.isEmpty) return {'ok': false, 'error': 'the active profile has no connection to borrow'};

  final now = DateTime.now();
  final profile = Profile.local(
    id: 'local-${const Uuid().v4()}',
    displayName: name,
    pinHash: pin == null ? null : computePinHash(pin as String),
    sortOrder: now.millisecondsSinceEpoch,
    createdAt: now,
  );
  await profiles.upsert(profile);
  for (final connection in seededBorrowRows(borrowed, profileId: profile.id, now: now)) {
    await profileConnections.upsert(connection);
  }
  return {'ok': true, 'profileId': profile.id};
}

/// The rows the seeded profile gets: every row of the lender, marked borrowed.
///
/// Borrowed, because that is what Verbinding lenen writes: without the flag the
/// seeded profile would carry the lender's owner and admin rights, and a
/// scenario built on it would prove the wrong thing. The Pleya Server row is
/// copied too, although the app itself never lends one: the Verify fixture
/// speaks only the Pleya protocol, so it is the only row there is to copy. As
/// a borrowed row it gives no admin rights.
@visibleForTesting
List<ProfileConnection> seededBorrowRows(
  List<ProfileConnection> lenderRows, {
  required String profileId,
  required DateTime now,
}) => [for (final row in lenderRows) row.copyWith(profileId: profileId, tokenAcquiredAt: now, borrowed: true)];
