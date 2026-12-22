import '../models/plex/plex_home_user.dart';
import 'plex_home_service.dart';
import 'profile.dart';

/// Which Plex Home user a local profile plays as, per Plex account connection.
///
/// A local profile reaches Plex through a join row (Verbinding lenen), and that
/// row names the Home user it borrowed. The binder records it here for the
/// profile it binds, so the synchronous callers of [plexSelfAccountId] can
/// answer without reading the database. Only valid for [profileId].
class PlexSelfBindings {
  const PlexSelfBindings({required this.profileId, required this.homeUserByAccount});

  final String profileId;

  /// Plex account connection id to the Home user uuid of the join row.
  final Map<String, String> homeUserByAccount;
}

/// The plex.tv account id of the signed-in profile.
///
/// This is the id space Tautulli reports in, so it is what decides whether a
/// row is "you": the Plex Media Server numbers the same person differently
/// (owner 1 on an owned server). Null when it cannot be resolved, in which case
/// callers show nobody as themselves rather than guess, which is a cosmetic
/// miss instead of a wrong claim about who is watching.
int? plexSelfAccountId(String? profileId, PlexHomeService homeService, {required PlexSelfBindings? local}) =>
    plexSelfAccountIdIn(profileId, homeService.current, local: local);

/// [plexSelfAccountId] against a snapshot of the Home users per connection.
///
/// A Plex Home profile carries the home user's uuid in its own id, which
/// resolves exactly.
///
/// A local profile is whoever its join row borrowed ([local]), which need not
/// be the admin: a local profile that borrowed a child's Home user is that
/// child, and answering "the admin" handed it the admin's Tautulli history
/// (DEC-062). It resolves only with exactly one Plex row; without [local] for
/// this profile, without a row, or with rows on two accounts, nobody is "you".
///
/// With no profile at all (no picker in use) the app is signed in as the
/// account itself, and the account is the admin entry in its own Home list.
/// Without that fallback the signed-in admin was never recognised outside Plex
/// Home, so their own stream showed up as somebody else watching. It only
/// speaks with a single Plex account connected: with two there is nothing to
/// say which one the caller means, and naming the wrong person as "you" would
/// hide a stream that is genuinely news.
int? plexSelfAccountIdIn(
  String? profileId,
  Map<String, List<PlexHomeUser>> homeUsers, {
  required PlexSelfBindings? local,
}) {
  final parsed = profileId == null ? null : parsePlexHomeProfileId(profileId);
  if (parsed != null) {
    final users = homeUsers[parsed.accountConnectionId];
    return users?.where((u) => u.uuid == parsed.homeUserUuid).firstOrNull?.id;
  }

  if (profileId != null) {
    if (local == null || local.profileId != profileId || local.homeUserByAccount.length != 1) return null;
    final row = local.homeUserByAccount.entries.single;
    if (row.value.isEmpty) return null;
    return homeUsers[row.key]?.where((u) => u.uuid == row.value).firstOrNull?.id;
  }

  final accounts = homeUsers.values.toList();
  if (accounts.length != 1) return null;
  return accounts.single.where((u) => u.admin).firstOrNull?.id;
}
