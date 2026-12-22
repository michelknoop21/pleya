import 'dart:async';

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

  TrackerSession _session;
  final TrackerHttpClient _http;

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

  void dispose() => _http.dispose();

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
  /// before the end or is not a list throws, and so does a list whose total
  /// changed while it was read, because entries then moved between the pages.
  ///
  /// The end comes from the page count Trakt answers with, not from the
  /// requested limit, which it may lower. Without that header the route may
  /// not paginate at all: then the next page is empty, or repeats this one.
  Future<List<dynamic>> _readAll(String path, {String? extended}) async {
    final all = <dynamic>[];
    String? previousBody;
    int? total;
    for (var page = 1; page <= _maxPages; page++) {
      final query = {'extended': ?extended, 'page': '$page', 'limit': '$_pageSize'};
      final res = await _response('GET', '$path?${Uri(queryParameters: query).query}');
      final items = TrackerHttpClient.decodeJson(res.body);
      if (items is! List) throw _unreadable('unexpected response shape');

      final pageCount = int.tryParse(res.headers['x-pagination-page-count'] ?? '');
      final itemCount = int.tryParse(res.headers['x-pagination-item-count'] ?? '');
      if (page > 1 && itemCount != total) throw _unreadable('list changed while it was read');
      total = itemCount;

      if (pageCount == null) {
        if (items.isEmpty || res.body == previousBody) return all;
      } else {
        if (pageCount > _maxPages) throw _unreadable('more than $_maxPages pages');
        if (items.isEmpty && page < pageCount) throw _unreadable('empty page $page of $pageCount');
        if (page >= pageCount) return all..addAll(items);
      }
      all.addAll(items);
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

    late final Future<TrackerSession> refresh;
    refresh = _doRefresh(refreshToken).whenComplete(() {
      if (identical(_refreshesByToken[refreshToken], refresh)) {
        _refreshesByToken.remove(refreshToken);
      }
    });
    _refreshesByToken[refreshToken] = refresh;
    return refresh;
  }

  /// Refreshes at `auth.trakt.tv`, the documented address. A link made before
  /// the move got its refresh token from the API host, and Trakt does not say
  /// whether the new address knows it. So a token refused there is offered once
  /// to the host that issued it, and the session only ends when both turn it
  /// down.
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
      final legacyRefused = switch (legacy.statusCode) {
        400 || 401 => traktOAuthError(legacy.body) == 'invalid_grant',
        // The old route is gone: the verdict of the new address stands.
        404 || 410 => true,
        _ => false,
      };
      isPermanent = refused && _permanentRefreshFailureStatuses.contains(res.statusCode) && legacyRefused;
    }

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

  /// Revoke the access token at Trakt. Best-effort; swallows network errors.
  Future<void> revoke() async {
    try {
      await _http.sendJson(
        'POST',
        Uri.parse(TraktConstants.revokeUrl),
        headers: TraktConstants.headers(),
        body: {'token': _session.accessToken, 'client_id': TraktConstants.clientId},
        timeout: TrackerConstants.revokeTimeout,
        operation: 'Trakt token revoke',
        allowedMethods: const {'POST'},
        followRedirects: false,
      );
    } catch (e) {
      appLogger.d('Trakt: revoke failed (non-fatal)', error: e);
    }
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
