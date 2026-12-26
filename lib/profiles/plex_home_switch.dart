import '../exceptions/media_server_exceptions.dart';
import '../i18n/strings.g.dart';
import '../services/plex_auth_service.dart';
import '../utils/app_logger.dart';
import 'plex_pin_proof_store.dart';

/// Outcome of a Plex Home user switch attempt.
enum PlexHomeSwitchStatus {
  success,
  cancelled,
  failed,

  /// plex.tv could not be reached, so nobody checked the PIN.
  unreachable,

  /// plex.tv no longer accepts the account's own sign-in (401), so nobody
  /// checked the PIN. Signing in to that account again is the way out.
  signInExpired,

  /// plex.tv could not be reached and the PIN matches the one it accepted on
  /// this device before. Proves the user; there is no new token.
  provenOffline,
}

class PlexHomeSwitchResult {
  final PlexHomeSwitchStatus status;
  final String? userToken;

  const PlexHomeSwitchResult._(this.status, this.userToken);

  /// plex.tv answered with a token. Not true for
  /// [PlexHomeSwitchStatus.provenOffline].
  bool get succeeded => status == PlexHomeSwitchStatus.success;
}

/// Callback that prompts the user for a Plex Home PIN during a single
/// `/home/users/{uuid}/switch` round-trip. The profile context is captured
/// by the caller. Returns the PIN string, or `null` if the user cancelled.
typedef PlexHomeSwitchPinPrompt = Future<String?> Function({String? errorMessage});

/// Switch into [homeUserUuid] on the account identified by [accountToken],
/// looping on Plex error code 1041 (invalid PIN). Returns the freshly minted
/// user-level token.
///
/// Pass [requiresPin] = true when the Home user has Plex's `protected` flag
/// set; otherwise the call is attempted without a PIN first and the loop
/// only kicks in if Plex returns 1041 anyway.
///
/// [pinProofs] and [connectionId] name the row this device keeps for the user:
/// a PIN plex.tv accepts is recorded there, one it refuses is dropped if it is
/// the PIN on file. [acceptOfflineProof] lets that row answer when plex.tv is
/// out of reach. Only opening a profile passes it; a refusal by plex.tv is
/// never put to the row.
///
/// Used by [ActiveProfileBinder] (lazy-fetching a missing token on
/// activation), the profile activation, the management gate and the borrow
/// flow (minting an independent token for a borrower).
Future<PlexHomeSwitchResult> switchPlexHomeUserWithPin({
  required PlexAuthService auth,
  required String accountToken,
  required String homeUserUuid,
  required bool requiresPin,
  required PlexHomeSwitchPinPrompt promptForPin,
  required PlexPinProofStore pinProofs,
  required String connectionId,
  bool acceptOfflineProof = false,
  String? logLabel,
}) async {
  String? pin;
  String? error;
  while (true) {
    if (requiresPin) {
      pin = await promptForPin(errorMessage: error);
      if (pin == null) return const PlexHomeSwitchResult._(PlexHomeSwitchStatus.cancelled, null);
    }
    try {
      final response = await auth.switchToUser(homeUserUuid, accountToken, pin: pin);
      // For a user without a PIN plex.tv takes any entry, so that proves nothing.
      if (pin != null && response.protected) await pinProofs.accepted(connectionId, homeUserUuid, pin);
      return PlexHomeSwitchResult._(PlexHomeSwitchStatus.success, response.authToken);
    } on MediaServerHttpException catch (e) {
      if (e.statusCode == 403 && _isInvalidPin(e)) {
        // Without a PIN nothing was wrong yet: Plex only says that it wants one.
        if (pin != null) {
          await pinProofs.refused(connectionId, homeUserUuid, pin);
          error = t.profiles.incorrectPinTryAgain;
        }
        pin = null;
        // Force the next iteration to prompt even when the caller didn't
        // expect a PIN — Plex disagrees about whether one is required.
        requiresPin = true;
        continue;
      }
      if (_isUnreachable(e)) {
        appLogger.w('switchPlexHomeUserWithPin: plex.tv unreachable (${e.type.name}, ${e.statusCode})');
        if (pin == null || !acceptOfflineProof) {
          return const PlexHomeSwitchResult._(PlexHomeSwitchStatus.unreachable, null);
        }
        switch (await pinProofs.check(connectionId, homeUserUuid, pin)) {
          case PlexPinCheck.match:
            return const PlexHomeSwitchResult._(PlexHomeSwitchStatus.provenOffline, null);
          case PlexPinCheck.unavailable:
            return const PlexHomeSwitchResult._(PlexHomeSwitchStatus.unreachable, null);
          case PlexPinCheck.mismatch:
            error = t.profiles.incorrectPinTryAgain;
          case PlexPinCheck.wait:
            final left = pinProofs.waitLeft(connectionId, homeUserUuid) ?? const Duration(seconds: 1);
            error = t.profiles.tooManyPinAttempts(seconds: (left.inMilliseconds / 1000).ceil());
        }
        pin = null;
        continue;
      }
      if (e.statusCode == 401) {
        appLogger.w('switchPlexHomeUserWithPin: the account has to sign in again');
        return const PlexHomeSwitchResult._(PlexHomeSwitchStatus.signInExpired, null);
      }
      appLogger.e('switchPlexHomeUserWithPin failed${logLabel == null ? '' : ' for $logLabel'}', error: e);
      return const PlexHomeSwitchResult._(PlexHomeSwitchStatus.failed, null);
    } catch (e, st) {
      appLogger.e(
        'switchPlexHomeUserWithPin failed${logLabel == null ? '' : ' for $logLabel'}',
        error: e,
        stackTrace: st,
      );
      return const PlexHomeSwitchResult._(PlexHomeSwitchStatus.failed, null);
    }
  }
}

/// No answer from plex.tv itself: no connection, a timeout, or a gateway in
/// front of it that says the service is down.
bool _isUnreachable(MediaServerHttpException e) {
  final status = e.statusCode;
  if (status == null) return e.type != MediaServerHttpErrorType.cancelled;
  return status == 502 || status == 503 || status == 504;
}

bool _isInvalidPin(MediaServerHttpException e) {
  final data = e.responseData;
  if (data is! Map) return false;
  final errors = data['errors'];
  if (errors is! List || errors.isEmpty) return false;
  final first = errors.first;
  return first is Map && first['code'] == 1041;
}
