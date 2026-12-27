part of '../../pleya_server_client.dart';

/// A stream session as the native player holds it: the non-secret id for the
/// URL and the secret for the cookie (DEC-051).
typedef _PleyaStreamSession = ({String id, String secret});

/// What the native player opens a Pleya stream with.
typedef _PleyaPlayerCredential = ({
  String sessionId,
  Map<String, String> headers,
  String? subtitleToken,
  void Function() hold,
  void Function() release,
  PlaybackStreamLease? lease,
});

/// The credential mpv gets for a Pleya stream.
///
/// mpv receives its headers once, at open, and replays them on every reconnect
/// and seek for as long as the film runs. An access token lives fifteen
/// minutes, so a reconnect after that came back 401 and the buffer ran dry
/// (Apple TV, build 462). A stream session does not age while it is used: the
/// server slides it on every request. mpv gets the non-secret id in the URL,
/// the secret as a `Cookie` header, and no bearer at all, because the server
/// checks a bearer before `ss` and refuses an expired one without looking at
/// the session.
///
/// `/subtitles` takes no stream session, and mpv sends one set of headers for
/// everything it opens. Sidecar URLs therefore carry a stream token of the same
/// version, the protocol's credential for a player that cannot set a header per
/// request; mpv reads them once, right after open, well inside its lifetime.
mixin _PleyaServerStreamSessionMethods on _PleyaServerRequests {
  MediaServerHttpClient get _http;
  MediaServerHttpClient Function() get _newHttp;

  /// How often a held session is used while nothing else uses it, such as a
  /// long pause. Well below the smallest `stream_session_ttl` a server
  /// accepts (five minutes), so one missed tick does not end a paused film.
  static const Duration _streamSessionKeepAlive = Duration(minutes: 2);

  /// The same against a server that counts devices. A device keeps its place
  /// by using its session within three minutes; this leaves room for a few
  /// missed ticks.
  static const Duration _countedKeepAlive = Duration(seconds: 30);

  /// After this long a pause the keep-alive stops, so that the place is free
  /// ten minutes after the pause began: these seven and the server's three.
  static const Duration _pausedKeepAlive = Duration(minutes: 7);

  static final RegExp _streamSessionIdPattern = RegExp(r'^[A-Za-z0-9-]+$');

  /// Sessions by version id, so a reopen reuses its slot. Against a server
  /// without `stream_session_end` they stay after playback, because nothing can
  /// end one; with it, [_letGoOfStreamSession] gives them back.
  final Map<String, _PleyaStreamSession> _streamSessions = {};

  /// The keep-alives of the results a player holds, so closing ends them.
  final Set<Timer> _streamSessionKeepAlives = {};

  /// Which results hold a session, by session id. A switch of quality or audio
  /// on one version hands the session over: the new result claims it before the
  /// old one lets go, and only the last one gives it back.
  final Map<String, Set<Object>> _streamSessionClaims = {};

  /// Sessions being given back, so a graceful close can wait for them.
  final Set<Future<void>> _returningStreamSessions = {};

  /// A session being opened per version, so two overlapping starts share one
  /// slot instead of leaving the first one orphaned.
  final Map<String, Future<_PleyaStreamSession?>> _openingStreamSessions = {};

  String _streamUrl(String versionId) =>
      '${connection.baseUrl}$pleyaProtocolPrefix/stream/${Uri.encodeComponent(versionId)}';

  /// The credential for playing [versionId], or null to keep the bearer
  /// header: the server has no stream sessions, or one could not be opened. A
  /// sidecar [subtitles] list needs its stream token as well.
  ///
  /// Throws [PlaybackDeviceLimitException] when a server that counts devices
  /// says the limit is reached: playing on with the bearer would step around
  /// the limit the owner set.
  ///
  /// Its keep-alive belongs to this one result: the player starts it with
  /// `hold` when it takes the result and ends it with `release` when the
  /// result leaves it. No ordering between results is needed, so a commit that
  /// arrives late or a result that is never taken cannot leak one.
  Future<_PleyaPlayerCredential?> _playerStreamCredential(String versionId, {required bool subtitles}) async {
    if (!wireCapabilities.streamSessions || isOfflineMode) return null;
    final claim = Object();
    // Claimed before the check below: a player that stops meanwhile must not
    // give back the session this start is about to use.
    final cached = _streamSessions[versionId];
    if (cached != null) _claimStreamSession(cached, claim);
    final _PleyaStreamSession? session;
    try {
      session = await _streamSession(versionId);
    } catch (_) {
      if (cached != null) _letGoOfStreamSession(versionId, cached, claim);
      rethrow;
    }
    if (session != null) _claimStreamSession(session, claim);
    if (cached != null && cached.id != session?.id) _letGoOfStreamSession(versionId, cached, claim);
    if (session == null) return null;
    String? subtitleToken;
    if (subtitles) {
      subtitleToken = await _streamToken(versionId);
      if (subtitleToken == null) {
        _letGoOfStreamSession(versionId, session, claim);
        return null;
      }
    }
    final counted = wireCapabilities.streamSessionEnd;
    final held = _HeldStreamSession(this, versionId, session, counted: counted);
    return (
      sessionId: session.id,
      headers: {'Cookie': '${_streamCookieName(session.id)}=${session.secret}'},
      subtitleToken: subtitleToken,
      hold: held.hold,
      release: () {
        if (!held.release()) return;
        _letGoOfStreamSession(versionId, session!, claim);
      },
      lease: counted ? held : null,
    );
  }

  /// A session for [versionId] that is alive now, or null.
  Future<_PleyaStreamSession?> _streamSession(String versionId) =>
      _openingStreamSessions[versionId] ??= _openStreamSession(versionId).whenComplete(() {
        _openingStreamSessions.remove(versionId);
      });

  Future<_PleyaStreamSession?> _openStreamSession(String versionId) async {
    final cached = _streamSessions[versionId];
    if (cached != null && _isOk(await _touchStreamSession(versionId, cached))) return cached;
    _streamSessions.remove(versionId);
    try {
      Future<MediaServerResponse> open() async => _http.post(
        '/auth/stream-session',
        body: jsonEncode({'version_id': versionId}),
        headers: await _session.authHeaders(),
        timeout: MediaServerTimeouts.interactive,
      );
      var response = await open();
      if (response.statusCode == 401) {
        _session.invalidateAccessToken();
        response = await open();
      }
      if (response.statusCode == 429 && wireCapabilities.streamSessionEnd) {
        if (_deviceLimit(response.data) case final refusal?) throw refusal;
      }
      throwIfHttpError(response);
      final id = PleyaStreamSession.fromJson(response.data as Map<String, dynamic>).streamSessionId;
      // Both halves end up in a header line mpv sends verbatim, so neither may
      // carry a separator.
      final secret = _streamSessionIdPattern.hasMatch(id)
          ? RegExp(
              '(?:^|[,;]\\s*)${_streamCookieName(id)}=([^;,\\s]+)',
            ).firstMatch(response.headers['set-cookie'] ?? '')
          : null;
      if (secret == null) {
        appLogger.w('PleyaServerClient: stream session answer had no usable cookie');
        return null;
      }
      return _streamSessions[versionId] = (id: id, secret: secret.group(1)!);
    } on PlaybackDeviceLimitException {
      rethrow;
    } catch (e) {
      appLogger.d('PleyaServerClient: no stream session, the player keeps the bearer header', error: e);
      return null;
    }
  }

  /// Use [session] once, the way the player would, and answer the status; the
  /// server slides the session on a 2xx. Null is a transport failure.
  Future<int?> _touchStreamSession(String versionId, _PleyaStreamSession session) async {
    try {
      final uri = Uri.parse(_streamUrl(versionId)).replace(queryParameters: {'ss': session.id});
      final request = http.Request('HEAD', uri)
        ..headers['Cookie'] = '${_streamCookieName(session.id)}=${session.secret}';
      final response = await _http.inner.send(request).timeout(MediaServerTimeouts.interactive);
      await response.stream.drain<void>();
      return response.statusCode;
    } catch (e) {
      appLogger.d('PleyaServerClient: stream session check failed', error: e);
      return null;
    }
  }

  static bool _isOk(int? status) => status != null && status >= 200 && status < 300;

  /// Answers after which asking again changes nothing. A 5xx or 429 from a
  /// restarting server or its proxy is not one of them.
  static const Set<int> _refusals = {401, 403, 404, 410};

  /// The refusal a 429 carries, or null when it is another kind of 429, such as
  /// one from a proxy: that one says nothing about who is watching.
  static PlaybackDeviceLimitException? _deviceLimit(Object? data) {
    final error = data is Map ? data['error'] : null;
    if (error is! Map || error['code'] != 'session.stream_session_limit') return null;
    final details = error['details'];
    final limit = details is Map ? details['limit'] : null;
    return PlaybackDeviceLimitException(limit is int && limit > 0 ? limit : null);
  }

  void _claimStreamSession(_PleyaStreamSession session, Object claim) =>
      (_streamSessionClaims[session.id] ??= {}).add(claim);

  /// Drop [claim] on [session]. The last one gives the session back to a server
  /// that has a route for it, so the place is free at once.
  void _letGoOfStreamSession(String versionId, _PleyaStreamSession session, Object claim) {
    final claims = _streamSessionClaims[session.id];
    if (claims == null || !claims.remove(claim) || claims.isNotEmpty) return;
    _streamSessionClaims.remove(session.id);
    if (!wireCapabilities.streamSessionEnd) return;
    if (_streamSessions[versionId]?.id == session.id) _streamSessions.remove(versionId);
    late final Future<void> returning;
    returning = _returnStreamSession(session.id).whenComplete(() => _returningStreamSessions.remove(returning));
    _returningStreamSessions.add(returning);
  }

  /// Best effort: a session that is not given back frees its place once it has
  /// not been used for three minutes.
  Future<void> _returnStreamSession(String id) async {
    final path = '/auth/stream-session/${Uri.encodeComponent(id)}';
    try {
      if (!_closed) {
        await _adminSend('DELETE', path);
        return;
      }
      // The profile was switched while the player still held it. Only the token
      // of the account that opened it may end it, and a closed session mints no
      // new one.
      final token = _session.cachedAccessToken;
      if (token == null) return;
      final client = _newHttp();
      try {
        await client.delete(
          path,
          headers: {'Authorization': 'Bearer $token'},
          timeout: MediaServerTimeouts.interactive,
        );
      } finally {
        client.close();
      }
    } catch (e) {
      appLogger.d('PleyaServerClient: could not give the stream session back', error: e);
    }
  }

  /// Wait for what is being given back, before the connection closes under it.
  Future<void> _awaitReturnedStreamSessions() => Future.wait(_returningStreamSessions.toList());

  void _releaseAllStreamSessions() {
    for (final timer in _streamSessionKeepAlives) {
      timer.cancel();
    }
    _streamSessionKeepAlives.clear();
  }

  /// A stream token for [versionId], or null. A failed mint is "no token", not
  /// an error the caller has to handle (`_postJson` throws on failure).
  Future<String?> _streamToken(String versionId) async {
    try {
      final json = await _postJson('/auth/stream-token', {'version_id': versionId});
      return json == null ? null : PleyaStreamToken.fromJson(json).streamToken;
    } catch (e) {
      appLogger.d('PleyaServerClient: stream token mint failed', error: e);
      return null;
    }
  }

  static String _streamCookieName(String sessionId) => 'pleya_ss_$sessionId';
}

/// One result's hold on a stream session: the keep-alive, and against a server
/// that counts devices also what the player hears about it.
class _HeldStreamSession implements PlaybackStreamLease {
  _HeldStreamSession(this._client, this._versionId, this._session, {required this.counted});

  final _PleyaServerStreamSessionMethods _client;
  final String _versionId;
  final _PleyaStreamSession _session;

  /// The server counts devices, so a long pause gives the place up and a lost
  /// session is reported. Without it the keep-alive only runs.
  final bool counted;

  @override
  void Function()? onLost;

  Timer? _keepAlive;
  Timer? _paused;
  bool _held = false;
  bool _released = false;
  bool _refused = false;
  bool _lost = false;

  void hold() {
    if (_client._closed || _released || _held) return;
    _held = true;
    _start();
  }

  /// False when it already was.
  bool release() {
    if (_released) return false;
    _released = true;
    onLost = null;
    _paused?.cancel();
    _stop();
    return true;
  }

  @override
  void setPlaying(bool playing) {
    if (!counted || _released) return;
    if (!playing) {
      _paused ??= Timer(_PleyaServerStreamSessionMethods._pausedKeepAlive, _stop);
      return;
    }
    final paused = _paused;
    if (paused == null) return;
    paused.cancel();
    _paused = null;
    if (!_held || _refused || _client._closed) return;
    // The pause may have outlasted the place, and the phone may have slept
    // through its ticks: ask now instead of on the next one.
    _stop();
    _start();
    unawaited(_use());
  }

  @override
  Future<bool> check() async {
    if (_lost) return true;
    if (_released || _client._closed) return false;
    await _use();
    return _lost;
  }

  void _start() {
    final every = counted
        ? _PleyaServerStreamSessionMethods._countedKeepAlive
        : _PleyaServerStreamSessionMethods._streamSessionKeepAlive;
    _client._streamSessionKeepAlives.add(_keepAlive = Timer.periodic(every, (_) => unawaited(_use())));
  }

  void _stop() {
    final timer = _keepAlive;
    if (timer == null) return;
    timer.cancel();
    _client._streamSessionKeepAlives.remove(timer);
    _keepAlive = null;
  }

  Future<void> _use() async {
    final status = await _client._touchStreamSession(_versionId, _session);
    // Refused: the session or the right to the title is gone, and asking again
    // changes nothing. A transport failure is worth the next tick.
    if (!_PleyaServerStreamSessionMethods._refusals.contains(status)) return;
    _refused = true;
    _stop();
    // Only a 401 says the session itself is gone; a new one helps then.
    if (status != 401 || !counted || _lost || _released) return;
    _lost = true;
    onLost?.call();
  }
}
