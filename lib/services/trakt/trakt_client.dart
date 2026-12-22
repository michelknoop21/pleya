import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../models/trakt/trakt_scrobble_request.dart';
import '../../models/trakt/trakt_title.dart';
import '../../models/trakt/trakt_user.dart';
import '../../utils/app_logger.dart';
import '../trackers/tracker_constants.dart';
import '../trackers/tracker_exceptions.dart';
import '../trackers/tracker_http_client.dart';
import '../trackers/tracker_session.dart';
import 'trakt_constants.dart';

/// HTTP wrapper for the Trakt REST API.
///
/// Holds a [TrackerSession] (refreshed in place on 401). Concurrent 401s are
/// coalesced so we only hit `/oauth/token` once per refresh.
class TraktClient {
  /// The out-of-band redirect the device flow was measured with on refresh.
  static const String _redirectUri = 'urn:ietf:wg:oauth:2.0:oob';

  /// The highest page size Trakt commonly allows; a higher one is lowered,
  /// not refused.
  static const int _pageSize = 250;

  /// Where [_readAll] gives up: 25,000 entries, 100 of the 500 reads Trakt
  /// allows per five minutes.
  static const int _maxPages = 100;

  static const Set<int> _scrobbleAllowedStatuses = {200, 201, 409};

  /// A refresh only ends the session when Trakt says the refresh token itself
  /// is dead. Any other refusal (a client or request shape Trakt does not
  /// accept, a block in front of the API) keeps the session and is retried.
  static const Set<int> _permanentRefreshFailureStatuses = {400, 401};

  /// Answers that mean the refresh token was not exchanged.
  static const Set<int> _refusedRefreshStatuses = {400, 401, 403, 404, 410};
  static final Map<String, Future<TrackerSession>> _refreshesByToken = {};

  /// How long no token request is made after a refresh that failed without
  /// ending the session. Without it every call to Trakt costs token requests
  /// for as long as the failure lasts.
  static const Duration _refreshPause = Duration(seconds: 30);
  static const Duration _maxRefreshPause = Duration(minutes: 15);

  /// Per refresh token, like [_refreshesByToken]: the scrobble and the sync
  /// client share one session.
  static final Map<String, DateTime> _refreshPausedUntil = {};

  @visibleForTesting
  static void debugResetRefreshPause() => _refreshPausedUntil.clear();

  TrackerSession _session;
  final TrackerHttpClient _http;
  Future<void>? _ownRefresh;
  bool _disposed = false;

  /// Fired when refresh fails permanently (e.g. `invalid_grant`). The provider
  /// uses this to clear the stored session and notify the UI.
  final void Function() onSessionInvalidated;

  /// Fired when refresh succeeds so the provider can persist the rotated
  /// access/refresh token pair and share it with the other active Trakt clients.
  final void Function(TrackerSession session)? onSessionUpdated;

  TraktClient(
    TrackerSession session, {
    required this.onSessionInvalidated,
    this.onSessionUpdated,
    http.Client? httpClient,
  }) : _session = session,
       _http = TrackerHttpClient(service: TrackerService.trakt, logLabel: 'Trakt', httpClient: httpClient);

  TrackerSession get session => _session;

  void updateSession(TrackerSession session) {
    _session = session;
  }

  /// A refresh on the wire is allowed to finish: Trakt has then already spent
  /// the old refresh token, and only the answer holds the new one.
  void dispose() {
    _disposed = true;
    final running = _ownRefresh;
    running == null ? _http.dispose() : unawaited(running.whenComplete(_http.dispose));
  }

  Future<TraktUser> getUserSettings() async {
    final res = await _request('GET', '/users/settings');
    return TraktUser.fromJson(res as Map<String, dynamic>);
  }

  Future<void> scrobbleStart(TraktScrobbleRequest body) =>
      _request('POST', '/scrobble/start', body: body.toJson(), allowStatuses: _scrobbleAllowedStatuses);

  Future<void> scrobblePause(TraktScrobbleRequest body) =>
      _request('POST', '/scrobble/pause', body: body.toJson(), allowStatuses: _scrobbleAllowedStatuses);

  Future<void> scrobbleStop(TraktScrobbleRequest body) =>
      _request('POST', '/scrobble/stop', body: body.toJson(), allowStatuses: _scrobbleAllowedStatuses);

  Future<void> addToHistory(TraktScrobbleRequest item, {String? watchedAt}) =>
      _request('POST', '/sync/history', body: item.toHistoryAddBody(watchedAt: watchedAt));

  Future<void> removeFromHistory(TraktScrobbleRequest item) =>
      _request('POST', '/sync/history/remove', body: item.toHistoryRemoveBody());

  Future<void> addRatings(Map<String, dynamic> body) =>
      _request('POST', '/sync/ratings', body: body, allowStatuses: const {200, 201});

  Future<void> removeRatings(Map<String, dynamic> body) => _request('POST', '/sync/ratings/remove', body: body);

  /// Every rating the user gave for one kind. Throws rather than answering
  /// with a part of them, see [_readAll].
  Future<List<dynamic>> getRatings(String type) => _readAll('/sync/ratings/$type');

  /// Every film or series the user has watched. Series come without their
  /// season and episode tree (`extended=noseasons`): the tree can be megabytes.
  /// Throws rather than answering with a part of them, see [_readAll].
  Future<List<TraktTitle>> getWatched({required bool shows}) async {
    final type = shows ? 'shows' : 'movies';
    return _titles(await _readAll('/sync/watched/$type', extended: shows ? 'noseasons' : null), shows: shows);
  }

  /// The newest [limit] entries of the user's watchlist for one kind.
  Future<List<TraktTitle>> getWatchlist({required bool shows, int limit = 50}) async {
    final type = shows ? 'shows' : 'movies';
    final res = await _request('GET', '/sync/watchlist/$type/added/desc?page=1&limit=$limit');
    return _titles(res, shows: shows);
  }

  /// Reads a list route to its last page (https://developer.trakt.tv/docs/pagination).
  ///
  /// The whole list or an error, never a part: a page that fails, is empty
  /// before the end or is not a list throws, and so does a list with another
  /// number of entries than the last page counts. The counts of earlier pages
  /// are not compared: Trakt may answer those from an older cache.
  ///
  /// The end comes from the page count Trakt answers with, not from the
  /// requested limit, which it may lower. Without that header the route may
  /// not paginate at all: then the next page is empty, or repeats this one.
  Future<List<dynamic>> _readAll(String path, {String? extended}) async {
    final all = <dynamic>[];
    String? previousBody;
    for (var page = 1; page <= _maxPages; page++) {
      final query = {'extended': ?extended, 'page': '$page', 'limit': '$_pageSize'};
      final res = await _response('GET', '$path?${Uri(queryParameters: query).query}');
      final items = TrackerHttpClient.decodeJson(res.body);
      if (items is! List) throw _unreadable('unexpected response shape');

      final pageCount = int.tryParse(res.headers['x-pagination-page-count'] ?? '');
      final itemCount = int.tryParse(res.headers['x-pagination-item-count'] ?? '');
      if (pageCount == null) {
        if (items.isEmpty || res.body == previousBody) return all;
      } else {
        if (pageCount > _maxPages) throw _unreadable('more than $_maxPages pages');
        if (items.isEmpty && page < pageCount) throw _unreadable('empty page $page of $pageCount');
      }
      all.addAll(items);
      if (pageCount != null && page >= pageCount) {
        if (itemCount != null && itemCount != all.length) {
          throw _unreadable('read ${all.length} of $itemCount entries');
        }
        return all;
      }
      previousBody = res.body;
    }
    throw _unreadable('more than $_maxPages pages');
  }

  static TrackerApiException _unreadable(String reason) =>
      TrackerApiException(service: TrackerService.trakt, statusCode: 200, body: reason);

  List<TraktTitle> _titles(dynamic res, {required bool shows}) {
    if (res is! List) throw _unreadable('unexpected response shape');
    return [for (final e in res) ?TraktTitle.fromEntry(e, isShow: shows)];
  }

  /// Personalized recommendations for the authenticated user.
  /// [type] is `movies` or `shows`. Returns raw Trakt item objects.
  Future<List<dynamic>> getRecommendations(String type, {int limit = 30}) async {
    final res = await _request('GET', '/recommendations/$type?limit=$limit&ignore_collected=false');
    return res is List ? res : const [];
  }

  /// Globally trending [type] (`movies`/`shows`). Each entry wraps the item
  /// under a `movie`/`show` key alongside a watcher count.
  Future<List<dynamic>> getTrending(String type, {int limit = 30}) async {
    final res = await _request('GET', '/$type/trending?limit=$limit');
    return res is List ? res : const [];
  }

  /// Globally popular [type] (`movies`/`shows`). Entries are bare item objects.
  Future<List<dynamic>> getPopular(String type, {int limit = 30}) async {
    final res = await _request('GET', '/$type/popular?limit=$limit');
    return res is List ? res : const [];
  }

  /// Refresh the access token. Coalesces concurrent calls so
  /// duplicate POSTs don't race when multiple in-flight requests hit 401.
  Future<TrackerSession> refresh() async {
    final String refreshToken;
    try {
      refreshToken = _session.requireRefreshToken(TrackerService.trakt);
    } on TrackerAuthException catch (e) {
      if (e.isPermanent) onSessionInvalidated();
      rethrow;
    }
    final existing = _refreshesByToken[refreshToken];
    if (existing != null) {
      try {
        final session = await existing;
        if (_session.refreshToken == refreshToken) {
          _session = session;
          onSessionUpdated?.call(session);
        }
        return _session;
      } on TrackerAuthException catch (e) {
        if (e.isPermanent && _session.refreshToken == refreshToken) {
          onSessionInvalidated();
        }
        rethrow;
      }
    }

    final pausedUntil = _refreshPausedUntil[refreshToken];
    if (pausedUntil != null && DateTime.now().isBefore(pausedUntil)) {
      throw const TrackerAuthException(service: TrackerService.trakt, message: 'Refresh paused after a failure');
    }

    late final Future<TrackerSession> refresh;
    refresh = _pausingOnFailure(refreshToken).whenComplete(() {
      if (identical(_refreshesByToken[refreshToken], refresh)) {
        _refreshesByToken.remove(refreshToken);
      }
    });
    _refreshesByToken[refreshToken] = refresh;
    final own = refresh.then<void>((_) {}, onError: (_) {});
    _ownRefresh = own;
    unawaited(
      own.whenComplete(() {
        if (identical(_ownRefresh, own)) _ownRefresh = null;
      }),
    );
    return refresh;
  }

  Future<TrackerSession> _pausingOnFailure(String refreshToken) async {
    _refreshPausedUntil.remove(refreshToken);
    try {
      return await _doRefresh(refreshToken);
    } catch (e) {
      if (e is! TrackerAuthException || !e.isPermanent) _pauseRefresh(refreshToken);
      rethrow;
    }
  }

  /// [answer] may ask for a longer pause with a `Retry-After`.
  static void _pauseRefresh(String refreshToken, [http.Response? answer]) {
    final asked = Duration(seconds: int.tryParse(answer?.headers['retry-after'] ?? '') ?? 0);
    final pause = asked < _refreshPause ? _refreshPause : (asked > _maxRefreshPause ? _maxRefreshPause : asked);
    final until = DateTime.now().add(pause);
    final current = _refreshPausedUntil[refreshToken];
    if (current == null || until.isAfter(current)) _refreshPausedUntil[refreshToken] = until;
  }

  /// Refreshes at `auth.trakt.tv`, the documented address. A link made before
  /// the move got its refresh token from the API host, and Trakt does not say
  /// whether the new address knows it. So a token refused there is offered once
  /// to the host that issued it.
  ///
  /// `invalid_grant` from the new address is final: Trakt then asks for a new
  /// link. Only a success of the old address saves the session; any other
  /// answer ends it, whatever that route became. A failure that says nothing
  /// about the token ([_isTransient], or no answer) keeps the session.
  ///
  /// A refresh token works once, so the second offer is made only after an
  /// answer that says no exchange took place. A timeout, a lost connection, a
  /// 429 or a 5xx may hide a finished exchange and is retried later at the
  /// first address.
  Future<TrackerSession> _doRefresh(String refreshToken) async {
    appLogger.d('Trakt: refreshing access token');
    final res = await _postRefresh(TraktConstants.tokenUrl, refreshToken);
    if (res.statusCode == 200) return _adoptRefreshed(res);
    if (_session.refreshToken != refreshToken) return _keepNewerSession(res);

    final refused = traktOAuthError(res.body) == 'invalid_grant';
    var isPermanent = false;
    if (_refusedRefreshStatuses.contains(res.statusCode)) {
      appLogger.w('Trakt: refresh refused (${_describe(res)}), trying the previous address');
      final legacy = await _postRefresh(TraktConstants.legacyTokenUrl, refreshToken);
      if (legacy.statusCode == 200) return _adoptRefreshed(legacy);
      if (_session.refreshToken != refreshToken) return _keepNewerSession(legacy);
      appLogger.w('Trakt: previous address refused too (${_describe(legacy)})');
      if (legacy.statusCode == 429) _pauseRefresh(refreshToken, legacy);
      isPermanent =
          refused && _permanentRefreshFailureStatuses.contains(res.statusCode) && !_isTransient(legacy.statusCode);
    }
    if (res.statusCode == 429) _pauseRefresh(refreshToken, res);

    if (isPermanent) {
      appLogger.w('Trakt: refresh failed permanently, session invalidated');
      onSessionInvalidated();
    } else {
      appLogger.w('Trakt: refresh failed (${_describe(res)}), session kept, will retry later');
    }
    throw TrackerAuthException(
      service: TrackerService.trakt,
      message: 'Refresh failed: HTTP ${res.statusCode}',
      statusCode: res.statusCode,
      isPermanent: isPermanent,
    );
  }

  static bool _isTransient(int status) => status == 408 || status == 429 || status >= 500;

  Future<http.Response> _postRefresh(String url, String refreshToken) => _http.sendJson(
    'POST',
    Uri.parse(url),
    headers: TraktConstants.headers(),
    body: {
      'refresh_token': refreshToken,
      'client_id': TraktConstants.clientId,
      'grant_type': 'refresh_token',
      'redirect_uri': _redirectUri,
    },
    timeout: TrackerConstants.refreshTimeout,
    operation: 'Trakt token refresh',
    allowedMethods: const {'POST'},
    followRedirects: false,
  );

  TrackerSession _adoptRefreshed(http.Response res) {
    _session = TrackerSession.fromTokenResponse(
      TrackerService.trakt,
      decodeTraktTokens(res.body),
    ).copyWith(username: _session.username);
    onSessionUpdated?.call(_session);
    return _session;
  }

  TrackerSession _keepNewerSession(http.Response res) {
    appLogger.d('Trakt: refresh failed (${res.statusCode}) after session update; keeping latest session');
    return _session;
  }

  /// Status and error code; the body itself is never logged.
  static String _describe(http.Response res) => 'HTTP ${res.statusCode} ${traktOAuthError(res.body) ?? ''}'.trim();

  /// Revokes the access token at Trakt. True only when Trakt confirmed it;
  /// never throws.
  Future<bool> revoke() async {
    try {
      final res = await _http.sendJson(
        'POST',
        Uri.parse(TraktConstants.revokeUrl),
        headers: TraktConstants.headers(),
        body: {'token': _session.accessToken, 'client_id': TraktConstants.clientId},
        timeout: TrackerConstants.revokeTimeout,
        operation: 'Trakt token revoke',
        allowedMethods: const {'POST'},
        followRedirects: false,
      );
      if (res.statusCode == 200) return true;
      appLogger.w('Trakt: revoke not confirmed (${_describe(res)})');
    } catch (e) {
      appLogger.w('Trakt: revoke not confirmed', error: e);
    }
    return false;
  }

  /// Send an authenticated request, refreshing on 401 and retrying once.
  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Set<int> allowStatuses = const {200, 201, 204},
  }) async =>
      TrackerHttpClient.decodeJson((await _response(method, path, body: body, allowStatuses: allowStatuses)).body);

  /// [_request] with the headers, for what is paginated.
  Future<http.Response> _response(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Set<int> allowStatuses = const {200, 201, 204},
  }) async {
    if (_session.needsRefresh) {
      try {
        await refresh();
      } catch (_) {
        // Fall through; the request will hit 401 naturally and retry.
      }
    }

    var res = await _send(method, path, body: body);

    if (res.statusCode == 401) {
      await refresh();
      res = await _send(method, path, body: body);
    }

    if (allowStatuses.contains(res.statusCode)) return res;

    if (res.statusCode == 429) {
      throw TrackerRateLimitException(
        service: TrackerService.trakt,
        retryAfterSeconds: int.tryParse(res.headers['retry-after'] ?? ''),
      );
    }

    throw TrackerApiException(service: TrackerService.trakt, statusCode: res.statusCode, body: res.body);
  }

  Future<http.Response> _send(String method, String path, {Map<String, dynamic>? body}) async {
    if (_disposed) throw http.ClientException('TraktClient is disposed');
    final uri = Uri.parse('${TraktConstants.apiBase}$path');
    final headers = TraktConstants.headers(accessToken: _session.accessToken);
    return _http.sendJson(
      method,
      uri,
      headers: headers,
      body: body,
      allowedMethods: const {'GET', 'POST', 'PUT', 'DELETE'},
    );
  }
}
