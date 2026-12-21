import 'dart:async';
import 'dart:convert';
import 'dart:math';

import '../connection/connection.dart';
import '../exceptions/media_server_exceptions.dart';
import '../models/pleya_server/pleya_wire.dart';
import '../utils/app_logger.dart';
import '../utils/log_redaction_manager.dart';
import 'pleya_server_auth_service.dart';

/// Holds the access token for one Pleya Server connection and keeps it alive.
///
/// ## Why this is a class and not three lines in the client
///
/// The refresh token rotates on every use and the old one dies immediately, so
/// two refreshes running at once are by definition a reuse: the second one
/// presents a token the server has already retired, answers
/// `auth.refresh_token_reused`, and the server may revoke the whole chain. A
/// screen that opens with four parallel requests would hit exactly that on the
/// first launch after a restart, when every one of them finds an expired
/// access token at the same moment.
///
/// So refreshing is single-flight: the first caller performs it and everyone
/// else awaits the same future. Pleya Web landed on the same rule for the same
/// reason.
///
/// ## A throttled refresh is not a lost session
///
/// `429 auth.rate_limited` answers before the server rotates anything, so the
/// stored token is still good. The session waits what the server asked for and
/// tries again inside the same single-flight future, so every caller waits with
/// it instead of starting a second attempt. After [refreshLimitAttempts] it gives
/// up on this round and hands the caller a [PleyaRateLimitedException]; the token
/// stays and [isRevoked] stays false, so the next request simply tries again.
///
/// ## What survives a restart
///
/// Only the refresh token, in the connection row. An access token is short
/// lived, so persisting one buys a few minutes and widens the window in which
/// a usable secret sits on disk. After a restart the session therefore starts
/// with no access token and mints one on the first request.
// The two private fields below are assigned from named parameters rather than
// through initializing formals so the public constructor keeps documented
// parameter names; dart_code_linter flags the pattern, and this is the one
// place it is deliberate.
// ignore_for_file: prefer_initializing_formals

class PleyaServerSession {
  PleyaServerSession({
    required PleyaServerConnection connection,
    required PleyaServerAuthService auth,
    this.onTokensRotated,
    DateTime Function()? now,
    Future<void> Function(Duration wait)? delay,
  }) : _connection = connection,
       _auth = auth,
       _now = now ?? DateTime.now,
       _delay = delay ?? Future<void>.delayed;

  /// Refresh this long before the access token actually expires. A token that
  /// is valid for another two seconds is not worth starting a request with:
  /// the request would outlive it and come back 401.
  static const Duration refreshMargin = Duration(seconds: 30);

  /// How many times one refresh may be answered with a 429 before it gives up.
  /// The server asks for two seconds at most, so this stays under five seconds.
  static const int refreshLimitAttempts = 3;

  /// Longer than this is not worth holding every caller for. Our server never
  /// asks for it, a proxy in front of it might.
  static const Duration refreshLimitMaxWait = Duration(seconds: 30);

  /// How long to wait before presenting the same token again after a refresh
  /// that got no answer.
  ///
  /// No answer does not mean no rotation: the server may have rotated and the
  /// reply was lost on the way back, which is what a device going to sleep or
  /// a dropped tunnel looks like. The server forgives a repeat of the old
  /// token for two minutes and revokes the sign-in after that, so the repeat
  /// has to come now and not at the next launch. These waits and the request
  /// timeouts between them stay well inside that window.
  static const List<Duration> lostAnswerRetryDelays = [Duration(seconds: 1), Duration(seconds: 4)];

  /// No repeat starts later than this after the first attempt. A server that
  /// is simply off answers every attempt with a timeout, and every caller
  /// waits on this one future: one repeat is worth that, a third is not.
  static const Duration lostAnswerRetryBudget = Duration(seconds: 20);

  final PleyaServerAuthService _auth;
  final DateTime Function() _now;
  final Future<void> Function(Duration wait) _delay;

  /// Called with the connection carrying the rotated refresh token, before the
  /// new access token is handed to anyone. Persisting must happen first: a
  /// rotation that is used but not stored leaves the row holding a token the
  /// server has already retired, and the next launch spends it on a revocation.
  final Future<void> Function(PleyaServerConnection connection)? onTokensRotated;

  /// Told when the signed-in role changed (promotion, demotion, account gone).
  void Function()? onRoleChanged;

  PleyaServerConnection _connection;
  PleyaServerConnection get connection => _connection;

  String? _accessToken;
  DateTime? _accessTokenExpiry;
  Future<String>? _inFlight;

  /// True once this session has stopped trusting its refresh token. It stays
  /// dead for the rest of its own life, because retrying a token the server
  /// just rejected only re-triggers the rejection.
  ///
  /// In memory only, and deliberately so. This used to also erase the token
  /// from the connection row, which turned a single bad answer into a
  /// permanent condition: the empty token survived the restart, every launch
  /// then failed before it reached the network, and the only way out was
  /// typing the server address again. Three things reach this line without
  /// anything having been revoked — a rotation whose response was lost, a
  /// second session spending the same token, and a 401 from a proxy or captive
  /// portal that never reached Pleya — so the token is kept and the next
  /// launch is allowed to try it. A chain that really is dead costs one failed
  /// refresh per launch; a chain that was fine recovers on its own.
  ///
  /// The connection itself is only ever removed by the user.
  bool get isRevoked => _revoked;
  bool _revoked = false;

  bool _closed = false;

  /// Whether the server said it accepts `attempt_id` on a refresh
  /// (`capabilities.refresh_attempt`). False until `GET /info` has answered:
  /// the request body is closed, and a server that does not know the field
  /// refuses the whole refresh. An attempt that is already stored in the row
  /// goes out regardless; it was made while the server did accept it.
  bool refreshAttemptSupported = false;

  /// True once [close] ran. A closed session never starts another refresh.
  bool get isClosed => _closed;

  /// Stop this session for good. A connection removed during a wait must not
  /// rotate its token afterwards: that would write it back. And a client that
  /// was replaced must not rotate either, because whoever replaced it now
  /// holds the chain and a second holder is what the server calls reuse.
  void close() => _closed = true;

  /// Take over [incoming] for a client that is being bound again.
  ///
  /// The session outlives the client: a rebind used to build a new session
  /// from the database copy, and then two sessions held one chain. Whichever
  /// rotated second presented a token the server had already retired, and the
  /// server answered by revoking the sign-in.
  ///
  /// [incoming] comes from the database and can be older than what this
  /// session holds in memory, so its token only wins when it is provably
  /// newer: a different token with a later sign-in time, which is what a fresh
  /// sign-in writes. A session whose own token was rejected has nothing to
  /// defend and takes any other token, also when the clock stepped back.
  /// Everything that is not a credential follows [incoming].
  ///
  /// A rebind also lifts a rejection, the way a new session used to: one more
  /// try per rebind, so a 401 from a proxy or a captive portal does not stick
  /// until the app restarts.
  void rebind(PleyaServerConnection incoming) {
    if (!takeNewerSignIn(incoming)) {
      final mine = _connection;
      _connection = incoming.copyWith(
        refreshToken: mine.refreshToken,
        role: mine.role,
        refreshAttemptId: mine.refreshAttemptId,
        status: mine.status,
        lastAuthenticatedAt: mine.lastAuthenticatedAt,
      );
    }
    _revoked = false;
  }

  /// Takes [incoming] when it carries a sign-in newer than the one held, by
  /// the rule on [rebind], and says whether it did. Unlike [rebind] it leaves
  /// a rejection standing when it takes nothing, so a caller that only passes
  /// by with its copy of the row does not spend another try on a dead token.
  bool takeNewerSignIn(PleyaServerConnection incoming) {
    final mine = _connection;
    final theirs = incoming.lastAuthenticatedAt;
    final ours = mine.lastAuthenticatedAt;
    final newer =
        incoming.refreshToken.isNotEmpty &&
        incoming.refreshToken != mine.refreshToken &&
        (mine.refreshToken.isEmpty || _revoked || (theirs != null && (ours == null || theirs.isAfter(ours))));
    if (!newer) return false;
    _connection = incoming;
    _unsaved = null;
    _revoked = false;
    invalidateAccessToken();
    return true;
  }

  /// The current access token, minting or refreshing one when needed.
  ///
  /// Throws [PleyaRefreshChainRevokedException] when the chain is gone, and
  /// whatever the transport threw when the server is simply unreachable. The
  /// two are deliberately different: one means sign in again, the other means
  /// try again later.
  ///
  /// Deliberately `async` so a revoked session rejects the returned future
  /// instead of throwing at the call site. Half the callers are inside a
  /// `Future.wait` or a `then`, and a synchronous throw there escapes the error
  /// handling they already have. The body still runs to `_refreshOnce`
  /// synchronously, which is what keeps the single-flight guarantee.
  Future<String> accessToken() async {
    if (_revoked) {
      throw const PleyaRefreshChainRevokedException('auth.refresh_token_reused');
    }
    final token = _accessToken;
    final expiry = _accessTokenExpiry;
    if (token != null && expiry != null && _now().isBefore(expiry.subtract(refreshMargin))) {
      return token;
    }
    return _refreshOnce();
  }

  /// The access token this session last minted, or null when there is none or
  /// it has run out.
  ///
  /// Synchronous and therefore never mints. It exists for
  /// `MediaServerClient.streamHeaders`, which is a getter the player reads at
  /// open time and cannot await. Handing over an expired token there would be
  /// worse than handing over nothing: nothing gives a clean 401 the player
  /// surfaces, an expired one gives the same 401 while looking authorised.
  String? get cachedAccessToken {
    final token = _accessToken;
    final expiry = _accessTokenExpiry;
    if (token == null || expiry == null) return null;
    return _now().isBefore(expiry) ? token : null;
  }

  /// Force the next request to mint a fresh token. Called after a 401 on a
  /// request that carried a token the session believed was still good, which
  /// happens when a server restarts and drops its signing key.
  void invalidateAccessToken() {
    _accessToken = null;
    _accessTokenExpiry = null;
  }

  /// Let a revoked session spend its stored refresh token one more time.
  ///
  /// A cold start already gets this for free: a fresh session object starts
  /// with `_revoked == false` and the kept token, which is how a chain that
  /// was never actually dead recovers after a restart. Within a running app
  /// there was no equivalent, so "reconnect" probed health forever without a
  /// single POST to `/auth/refresh` (log jv19q: four probes, zero attempts).
  ///
  /// Only ever called from an explicit user action. Wiring it to a timer or a
  /// sweep would turn a genuinely dead chain into a refresh storm, and the
  /// server answers each of those with the same rejection.
  void retryAfterRejection() {
    if (!_revoked) return;
    _revoked = false;
    invalidateAccessToken();
  }

  Future<String> _refreshOnce() {
    final existing = _inFlight;
    if (existing != null) return existing;
    final future = _performRefresh();
    _inFlight = future;
    return future.whenComplete(() {
      if (identical(_inFlight, future)) _inFlight = null;
    });
  }

  Future<String> _performRefresh() async {
    var limited = 0;
    var lostAnswers = 0;
    final started = _now();
    while (true) {
      try {
        return await _refreshAttempt();
      } on PleyaRateLimitedException catch (e) {
        final wait = Duration(milliseconds: e.retryAfterMs ?? 1000);
        if (++limited >= refreshLimitAttempts || wait > refreshLimitMaxWait) rethrow;
        await _delay(wait);
        // A sign-in may have landed during the wait; it owns the session now.
        final token = _accessToken;
        final expiry = _accessTokenExpiry;
        if (token != null && expiry != null && _now().isBefore(expiry.subtract(refreshMargin))) return token;
        if (_closed) rethrow;
      } on MediaServerException catch (e) {
        if (!_isLostAnswer(e) || _closed || lostAnswers >= lostAnswerRetryDelays.length) rethrow;
        if (_now().difference(started) > lostAnswerRetryBudget) rethrow;
        appLogger.w('PleyaServerSession: refresh got no answer, repeating it now', error: e);
        await _delay(lostAnswerRetryDelays[lostAnswers++]);
        if (_closed) rethrow;
      }
    }
  }

  /// Whether [error] leaves open that the server rotated the token.
  ///
  /// A timeout, a dropped connection and a gateway error all do: the request
  /// may have arrived and only the reply went missing. An answer from Pleya
  /// itself does not, and neither does a redirect or a refusal from a proxy,
  /// which never passed the request on.
  static bool _isLostAnswer(MediaServerException error) => switch (error) {
    MediaServerAuthException() => false,
    MediaServerUrlException() => true,
    MediaServerHttpException(:final statusCode, :final type) =>
      statusCode == null ? type != MediaServerHttpErrorType.cancelled : statusCode >= 500,
    _ => false,
  };

  /// A rotation whose write to disk failed. The server has moved on to this
  /// pair and the row still holds the token before it.
  ({String accessToken, DateTime expiry})? _unsaved;

  Future<String> _refreshAttempt() async {
    if (_closed) throw _closedError();
    // A rotation that did not reach the disk is finished first, by writing it
    // again. Rotating once more instead would present the unsaved token, and
    // from then on the server no longer forgives the token still on disk: a
    // restart would cost the sign-in. Retrying only the write keeps that open.
    if (_unsaved case final unsaved?) {
      final savingToken = _connection.refreshToken;
      try {
        await _persist();
      } catch (_) {
        if (_closed) throw _closedError();
        if (_connection.refreshToken != savingToken) return _continueWithCurrentSignIn();
        rethrow;
      }
      if (_closed) throw _closedError();
      // A sign-in that landed during the write dropped this pair; its access
      // token belongs to the chain that sign-in replaced.
      if (_connection.refreshToken != savingToken) return _continueWithCurrentSignIn();
      _unsaved = null;
      if (_now().isBefore(unsaved.expiry.subtract(refreshMargin))) {
        _accessToken = unsaved.accessToken;
        _accessTokenExpiry = unsaved.expiry;
        return unsaved.accessToken;
      }
    }
    final refreshToken = _connection.refreshToken;
    if (refreshToken.isEmpty) {
      _revoked = true;
      throw const PleyaNoStoredCredentialsException();
    }
    final attemptId = await _attemptIdFor(refreshToken);
    if (_closed) throw _closedError();
    if (_connection.refreshToken != refreshToken) return _continueWithCurrentSignIn();
    final PleyaTokenPair pair;
    try {
      pair = await _auth.refresh(baseUrl: _connection.baseUrl, refreshToken: refreshToken, attemptId: attemptId);
    } on PleyaRefreshChainRevokedException {
      // Dead for this session, but the token stays on disk. See the note on
      // [isRevoked] for why erasing it was worse than keeping it.
      // A sign-in that landed meanwhile replaced the token this answer is
      // about. Its own token has not been tried yet, so that comes next.
      if (_connection.refreshToken != refreshToken) return _refreshAttempt();
      _revoked = true;
      rethrow;
    } on MediaServerAuthException catch (e) {
      // A 401 or 403 means this token did not work. That is a reason to stop
      // spending it for now, not a reason to destroy it. A 429 says nothing
      // about the token at all.
      if (_connection.refreshToken != refreshToken) return _refreshAttempt();
      // With an attempt id on board Pleya's own `auth.token_invalid` has two
      // readings: the token is dead, or the request was refused whole, which
      // is what a server does that was set back to a version without the
      // field. Nothing was rotated in the second case, so the same token goes
      // out once more without the id and that answer decides (protocol 17d.6).
      //
      // Only on Pleya's own answer. A 401 from a proxy or a captive portal
      // says nothing about the request, and giving up the id for it would
      // throw away the proof a later repeat needs. For the same reason the id
      // comes back when the bare request is refused too.
      if (attemptId != null && e is PleyaAuthRejectedException && e.code == 'auth.token_invalid') {
        refreshAttemptSupported = false;
        _connection = _connection.copyWith(refreshAttemptId: '');
        try {
          return await _refreshAttempt();
        } on MediaServerException {
          if (_connection.refreshToken == refreshToken && _connection.refreshAttemptId.isEmpty) {
            _connection = _connection.copyWith(refreshAttemptId: attemptId);
          }
          rethrow;
        }
      }
      if (e.statusCode == 401 || e.statusCode == 403) _revoked = true;
      rethrow;
    }

    // The connection was removed while the server answered. Writing the new
    // token now would bring its row back.
    if (_closed) throw _closedError();
    // A sign-in replaced the token while this refresh was under way. Its chain
    // is the one to keep; this answer belongs to the chain it replaced.
    if (_connection.refreshToken != refreshToken) return _refreshAttempt();

    LogRedactionManager.registerServer(_connection.baseUrl, pair.accessToken);
    // The attempt ends here: its id belonged to the token that was just spent.
    _connection = _connection.copyWith(
      refreshToken: pair.refreshToken,
      refreshAttemptId: '',
      status: ConnectionStatus.online,
      lastAuthenticatedAt: _now(),
    );
    final expiry = _now().add(Duration(milliseconds: pair.expiresInMs));
    // Persist before handing the access token out. If the app dies between
    // these two lines the worst case is a refresh that is stored but unused,
    // which costs one extra rotation. The reverse order costs the chain.
    try {
      await _persist();
    } catch (_) {
      if (_closed) throw _closedError();
      if (_connection.refreshToken != pair.refreshToken) return _continueWithCurrentSignIn();
      _unsaved = (accessToken: pair.accessToken, expiry: expiry);
      rethrow;
    }
    if (_closed) throw _closedError();
    if (_connection.refreshToken != pair.refreshToken) return _continueWithCurrentSignIn();
    _accessToken = pair.accessToken;
    _accessTokenExpiry = expiry;
    return pair.accessToken;
  }

  /// The attempt id to send with a refresh of [refreshToken], or null when
  /// none goes out (protocol 17d.6).
  ///
  /// One id per token. A refresh that got no answer is repeated with the id
  /// already in the row, also after a restart: to the server that id is the
  /// proof that the repeat comes from the device that made the first attempt,
  /// and it then answers long after its two minutes of grace are over. The id
  /// is written to the row before the request leaves; one that lived only in
  /// memory would be gone after the restart it exists for.
  Future<String?> _attemptIdFor(String refreshToken) async {
    final stored = _connection.refreshAttemptId;
    if (stored.isNotEmpty) return stored;
    if (!refreshAttemptSupported) return null;
    final id = _newAttemptId();
    _connection = _connection.copyWith(refreshAttemptId: id);
    try {
      await _persist();
    } catch (_) {
      // No worse off than a server without the field: this refresh goes out
      // bare and has the grace window only.
      if (_connection.refreshAttemptId == id) _connection = _connection.copyWith(refreshAttemptId: '');
      return null;
    }
    return id;
  }

  static final _attemptRandom = Random.secure();

  /// 128 random bits as 22 base64url characters, the least the server takes.
  static String _newAttemptId() =>
      base64UrlEncode(List<int>.generate(16, (_) => _attemptRandom.nextInt(256))).replaceAll('=', '');

  /// Remain in the current single-flight. Calling accessToken() here would
  /// wait on the very refresh that is trying to finish.
  Future<String> _continueWithCurrentSignIn() async {
    final token = _accessToken;
    final expiry = _accessTokenExpiry;
    if (token != null && expiry != null && _now().isBefore(expiry.subtract(refreshMargin))) return token;
    return _refreshAttempt();
  }

  static MediaServerHttpException _closedError() =>
      MediaServerHttpException(type: MediaServerHttpErrorType.cancelled, message: 'Pleya Server session is closed');

  /// Seed the session from a sign-in that just happened, so the first request
  /// does not spend a rotation on a token that is seconds old.
  void adoptTokens(PleyaTokenPair pair) {
    LogRedactionManager.registerServer(_connection.baseUrl, pair.accessToken);
    _revoked = false;
    _unsaved = null;
    _accessToken = pair.accessToken;
    _accessTokenExpiry = _now().add(Duration(milliseconds: pair.expiresInMs));
    _connection = _connection.copyWith(
      refreshToken: pair.refreshToken,
      refreshAttemptId: '',
      status: ConnectionStatus.online,
      lastAuthenticatedAt: _now(),
    );
  }

  /// Record the role `/users/me` just reported. Persisted through the same
  /// listener as a rotation, so an admin stays known across a cold start
  /// with the server offline. A failed write is logged, not thrown: the
  /// in-memory role is already current and the next probe writes again.
  Future<void> adoptRole(String role) async {
    if (role == _connection.role) return;
    _connection = _connection.copyWith(role: role);
    // The authority checks read the role live: whoever tracks rights must hear
    // that it moved, also when it moves back.
    onRoleChanged?.call();
    try {
      await _persist();
    } catch (_) {
      // _persist already logged it.
    }
  }

  /// A failed write leaves the rotated token stranded in memory: disk still
  /// has the token this rotation just spent, and by the time anyone tries
  /// again the server has already moved past it. A cold start before the
  /// next successful persist would present that stale token as reuse and
  /// revoke the whole chain — the exact failure this class exists to avoid.
  /// Swallowing the error here used to let that happen silently. Propagating
  /// it instead fails this call: [_accessToken] is never set, and the next
  /// [accessToken] tries the write again without rotating once more (see
  /// [_unsaved]). Until a write succeeds the session hands out no token.
  ///
  /// Writes run one at a time and each writes [_connection] as it is when its
  /// turn comes. A role write and a rotation can both be pending; without the
  /// queue the role write could land last and put the spent token back.
  Future<void> _persist() {
    final listener = onTokensRotated;
    if (listener == null) return Future.value();
    final write = _persistQueue.then((_) async {
      try {
        await listener(_connection);
      } catch (e, st) {
        appLogger.e('PleyaServerSession: failed to persist rotated refresh token', error: e, stackTrace: st);
        rethrow;
      }
    });
    _persistQueue = write.then<void>((_) {}, onError: (Object _) {});
    return write;
  }

  Future<void> _persistQueue = Future.value();

  /// Authorization header for a request, or an empty map when the session
  /// cannot produce a token. Callers that must fail loudly use [accessToken].
  Future<Map<String, String>> authHeaders() async {
    final token = await accessToken();
    return {'Authorization': 'Bearer $token'};
  }
}
