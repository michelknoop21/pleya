import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../trackers/tracker_user_agent.dart';

/// Trakt API client id and base URLs.
///
/// Only the public client id is bundled. The device-code flow, token refresh
/// and revoke work without a client secret (measured 11 October 2026, see
/// docs/ROADMAP.md "BP-07 Trakt-poort"), and a secret never goes into a
/// dart-define because it is readable from the binary.
class TraktConstants {
  TraktConstants._();

  // Registered Trakt app client id, injected at build time. Register your own
  // app at https://trakt.tv/oauth/applications and pass it via
  // --dart-define=TRAKT_CLIENT_ID=...
  // Empty by default so no third-party app identity is shipped.
  static const String clientId = String.fromEnvironment('TRAKT_CLIENT_ID');

  /// Whether Trakt integration has been configured for this build: a client
  /// id is all it needs.
  static bool get isConfigured => configuredFor(clientId);

  @visibleForTesting
  static bool configuredFor(String id) => id.isNotEmpty;

  static const String apiBase = 'https://api.trakt.tv';
  static const String apiVersion = '2';

  /// Every OAuth route lives here and not on [apiBase]
  /// (https://developer.trakt.tv/docs/authentication-oauth).
  static const String authBase = 'https://auth.trakt.tv';

  /// Where a user types the code, when Trakt answers without a usable address.
  static const String activateUrl = '$authBase/activate';

  static const String deviceCodeUrl = '$authBase/oauth/device/code';
  static const String deviceTokenUrl = '$authBase/oauth/device/token';
  static const String tokenUrl = '$authBase/oauth/token';
  static const String revokeUrl = '$authBase/oauth/revoke';

  /// The token route on the API host, where Pleya linked and refreshed until
  /// December 2026. Only for a refresh token [tokenUrl] refuses: see
  /// `TraktClient._doRefresh`. Can go once no session from before that is left.
  static const String legacyTokenUrl = '$apiBase/oauth/token';

  // Scopes — Trakt's OAuth doesn't use granular scopes; "public" is the only value
  static const String scope = 'public';

  /// Headers required on every Trakt API call. Reading public data takes
  /// [clientId] alone: no [accessToken], so no account.
  static Map<String, String> headers({String? accessToken, String clientId = clientId}) {
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'User-Agent': TrackerUserAgent.value,
      'trakt-api-version': apiVersion,
      'trakt-api-key': clientId,
      if (accessToken != null) 'Authorization': 'Bearer $accessToken',
    };
  }
}

/// The OAuth error code in a refusal (`invalid_grant`), or null. The only part
/// of an answer of the OAuth routes that may be logged: the rest of the body
/// can hold a token.
String? traktOAuthError(String body) {
  try {
    final decoded = json.decode(body);
    final error = decoded is Map ? decoded['error'] : null;
    return error is String && RegExp(r'^[a-z_]{1,40}$').hasMatch(error) ? error : null;
  } catch (_) {
    return null;
  }
}

/// The answer of an OAuth route that holds a token or a device code. Its own
/// error, because the message of a [FormatException] from `json.decode` quotes
/// the text it choked on.
Map<String, dynamic> decodeTraktTokens(String body) {
  try {
    return json.decode(body) as Map<String, dynamic>;
  } catch (_) {
    throw const FormatException('Trakt: unreadable OAuth answer');
  }
}

/// The activation address of a device-code answer, or the fixed one when it is
/// not https on trakt.tv: the app opens it in the browser.
String traktActivateUrl(Object? answered) {
  final uri = answered is String ? Uri.tryParse(answered) : null;
  final trusted = uri != null && uri.scheme == 'https' && (uri.host == 'trakt.tv' || uri.host.endsWith('.trakt.tv'));
  return trusted ? '$uri' : TraktConstants.activateUrl;
}

/// Build a `SharedPreferences` key scoped to the given Plex profile UUID.
/// Mirrors the `_userPrefix` pattern in [StorageService] so each profile gets
/// its own Trakt session and sync queue.
String traktUserKey(String userUuid, String baseKey) => userUuid.isEmpty ? baseKey : 'user_${userUuid}_$baseKey';

/// Scrobble lifecycle state sent to Trakt's `/scrobble/{name}` endpoints.
enum TraktScrobbleState { start, pause, stop }

/// Direction of a watched-status sync push.
enum TraktSyncOp {
  add,
  remove;

  static TraktSyncOp fromName(String name) =>
      values.firstWhere((v) => v.name == name, orElse: () => throw ArgumentError('Unknown TraktSyncOp: $name'));
}

/// Trakt-relevant media types. Accepts the neutral [MediaKind.id] string
/// (`'movie'`, `'episode'`) used across both Plex and Jellyfin watch events.
enum TraktMediaKind {
  movie,
  episode;

  static TraktMediaKind? tryFromMediaKindId(String type) => switch (type) {
    'movie' => movie,
    'episode' => episode,
    _ => null,
  };

  static TraktMediaKind fromName(String name) =>
      values.firstWhere((v) => v.name == name, orElse: () => throw ArgumentError('Unknown TraktMediaKind: $name'));
}
