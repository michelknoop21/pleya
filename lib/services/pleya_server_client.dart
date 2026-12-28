import 'dart:async';
import 'dart:convert';
import 'dart:io' show Directory;
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:http/http.dart' as http;
import 'package:collection/collection.dart' show ListExtensions, IterableExtension;
import 'package:crypto/crypto.dart' show sha256;
import 'package:uuid/uuid.dart';

import '../connection/connection.dart';
import '../media/deferred_subtitle.dart';
import '../media/episode_collection.dart';
import '../automation/pleya_verify.dart';
import '../utils/continue_watching_merge.dart';
import '../exceptions/identity_lookup_exceptions.dart';
import '../exceptions/media_server_exceptions.dart';
import '../media/download_resolution.dart';
import '../media/external_rating.dart';
import '../media/server_administration.dart';
import '../media/server_authority_guard.dart';
import '../media/ids.dart';
import '../media/item_watcher.dart';
import '../media/library_filter_result.dart';
import '../media/media_filter.dart';
import '../media/library_first_character.dart';
import '../media/library_query.dart';
import '../media/live_tv_dvr_support.dart';
import '../media/live_tv_support.dart';
import '../media/media_backend.dart';
import '../media/unified/carried_external_ids.dart';
import '../mpv/models.dart' show SubtitleTrack;
import '../media/media_file_info.dart';
import '../media/media_hub.dart';
import '../media/media_identity.dart';
import '../media/media_item.dart';
import '../media/track_language_choice.dart';
import '../media/media_kind.dart';
import '../media/recent_show_additions.dart';
import '../media/media_library.dart';
import '../media/media_playlist.dart';
import '../media/media_review.dart';
import '../media/media_role.dart';
import '../media/media_server_client.dart';
import '../media/media_sort.dart';
import '../media/media_source_info.dart';
import '../media/media_stream.dart';
import '../media/media_version.dart';
import '../media/noop_live_tv_support.dart';
import '../media/playback_report_metadata.dart';
import '../media/server_capabilities.dart';
import '../i18n/strings.g.dart';
import '../models/pleya_server/pleya_wire.dart';
import '../models/pleya_server/pleya_wire_activity.dart';
import '../models/pleya_server/pleya_wire_companion.dart';
import '../models/pleya_server/pleya_wire_library.dart';
import '../models/pleya_server/pleya_wire_lists.dart';
import '../models/pleya_server/pleya_wire_playback.dart';
import '../utils/app_logger.dart';
import '../utils/external_ids.dart';
import '../utils/language_codes.dart';
import '../utils/media_server_http_client.dart';
import '../utils/media_server_timeouts.dart';
import '../utils/watch_state_notifier.dart';
import 'pleya_subtitle_fetcher.dart';
import 'api_cache.dart';
import 'cached_playback_metadata_service.dart';
import 'download_artwork_helpers.dart';
import 'memory/memory_models.dart';
import 'memory/memory_sync_models.dart';
import 'device_capabilities_service.dart';
import 'playback_initialization_types.dart';
import 'playback_stream_evidence.dart';
import 'pleya_server_api_cache.dart';
import 'pleya_server_auth_service.dart';
import 'image_cache_service.dart';
import 'pleya_server_capabilities.dart';
import 'pleya_server_client/pleya_device_capabilities_wire.dart';
import 'pleya_server_cursor_ledger.dart';
import 'pleya_server_mappers.dart';
import 'pleya_server_session.dart';
import 'pleya_server_watch_ledger.dart';
import 'scrub_preview_source.dart';

part 'pleya_server_client/parts/seam.dart';
part 'pleya_server_client/parts/artwork.dart';
part 'pleya_server_client/parts/browse.dart';
part 'pleya_server_client/parts/related.dart';
part 'pleya_server_client/parts/search.dart';
part 'pleya_server_client/parts/stream_session.dart';
part 'pleya_server_client/parts/playback.dart';
part 'pleya_server_client/parts/personal.dart';
part 'pleya_server_client/parts/lists.dart';
part 'pleya_server_client/parts/memory.dart';
part 'pleya_server_client/parts/downloads.dart';
part 'pleya_server_client/parts/unsupported.dart';
part 'pleya_server_client/parts/admin.dart';
part 'pleya_server_client/parts/media_delete.dart';
part 'pleya_server_client/parts/verify_detail.dart';
part 'pleya_server_client/parts/companion.dart';

/// [MediaServerClient] over a Pleya Server, speaking Pleya Protocol v1.
///
/// Modelled on the Jellyfin client rather than the Plex one, because the shape
/// matches: one endpoint, one identity, no account cloud in front and no server
/// discovery. What it deliberately does not copy is Jellyfin's semantics. The
/// protocol is its own thing and the mapper is the only place the two
/// vocabularies meet.
///
/// ## Capabilities come off the wire
///
/// `GET /info` is the source of truth, refreshed on every health probe. Before
/// the first successful answer the client runs on
/// [PleyaServerCapabilityResolver.unknown], which claims nothing at all: a
/// connection that has not answered is not a server that browses, and a screen
/// that assumes otherwise calls an endpoint that may not be there.
///
/// ## What this covers
///
/// PS-3 brought libraries, browsing, children, hubs, search and artwork. PS-4
/// adds direct play and watch state, with the ownership model from DEC-049
/// behind it. Personal features, downloads, collections and playlists have
/// their own parts; Live TV still answers through `_PleyaServerUnsupportedMethods`.
/// Scans, jobs and user administration live in `_PleyaServerAdminMethods`.
// The private fields below are assigned from named constructor parameters
// rather than through initializing formals, because Dart has no private named
// parameter. dart_code_linter flags the pattern; here it is unavoidable.
// ignore_for_file: prefer_initializing_formals
class PleyaServerClient
    with
        MediaServerCacheMixin,
        _PleyaServerRequests,
        _PleyaServerBrowseMethods,
        _PleyaServerRelatedMethods,
        _PleyaServerSearchMethods,
        _PleyaServerArtworkMethods,
        _PleyaServerStreamSessionMethods,
        _PleyaServerPlaybackMethods,
        _PleyaServerPersonalMethods,
        _PleyaServerListMethods,
        _PleyaServerDownloadMethods,
        _PleyaServerUnsupportedMethods,
        _PleyaServerAdminMethods,
        _PleyaServerMediaDeleteMethods,
        _PleyaVerifyDetailMethods,
        ServerAuthorityGuard
    implements
        MediaServerClient,
        LibraryLookupClient,
        FreshMediaItemClient,
        HouseholdActivityClient,
        CopyStateClient,
        ScopedMediaServerClient,
        GracefullyCloseable {
  @override
  Future<MediaItem?> fetchFreshItem(String id) async {
    if (!wireCapabilities.watchState) return null;
    // The item endpoint is network-only, but user_state is optional. A
    // catalogue-only answer cannot replace this session's local stop.
    // No answer at all throws, so a start can tell it from "no position".
    final item = await fetchItem(id, orThrow: true);
    return item?.viewOffsetMs == null ? null : item;
  }

  /// Not [fetchFreshItem]: a title nobody touched carries `user_state: null`,
  /// and for a copy that is an answer. `play_count` stays where it was after a
  /// mark as unwatched, so what counts here is `watched`.
  @override
  Future<MediaItem?> readCopyState(String id) async {
    if (_offlineMode) throw StateError('Offline: no answer about $id');
    final response = await _authorizedGet('/items/${Uri.encodeComponent(id)}');
    if (response.statusCode == 404) return null;
    final data = response.data;
    if (response.statusCode >= 400 || data is! Map<String, dynamic>) {
      throw StateError('No answer about $id: ${response.statusCode}');
    }
    final wire = PleyaItem.fromJson(data);
    final item = PleyaServerMappers.mediaItem(
      wire,
      serverId: serverId.toString(),
      serverName: serverName,
      useAppliedExternalIds: wireCapabilities.appliedExternalIdentity,
      identityKnown: _identityCapabilitiesKnown,
    );
    final state = wire.userState;
    return item.copyWith(viewCount: state != null && state.watched ? math.max(state.playCount, 1) : 0);
  }

  PleyaServerClient._({
    required PleyaServerSession session,
    required MediaServerHttpClient http,
    required bool ownsSession,
    required MediaServerHttpClient Function() newHttp,
  }) : _session = session,
       _http = http,
       _newHttp = newHttp,
       _ownsSession = ownsSession;

  /// Build a client for [connection].
  ///
  /// No network traffic happens here. The first request mints an access token
  /// from the stored refresh token, and [refreshCapabilities] fills in what the
  /// server can do; until then the client is deliberately incapable.
  ///
  /// [onConnectionUpdated] is how a rotated refresh token reaches the
  /// connection registry. Without it a restart would present a retired token
  /// and spend the chain.
  ///
  /// [session] hands the client a session that already exists, for a client
  /// that replaces another one on the same connection. The token chain then
  /// keeps one holder across the replacement, and closing this client leaves
  /// the session to whoever owns it. [connection] must be that session's own.
  /// [sessionOutlivesClient] says the same of a session built here: the caller
  /// keeps it for the client that will replace this one.
  static PleyaServerClient create(
    PleyaServerConnection connection, {
    PleyaServerAuthService? auth,
    Future<void> Function(PleyaServerConnection connection)? onConnectionUpdated,
    http.Client Function()? httpClientFactory,
    PleyaServerSession? session,
    bool sessionOutlivesClient = false,
  }) {
    final authService = auth ?? PleyaServerAuthService(httpClientFactory: httpClientFactory);
    MediaServerHttpClient newHttp() => MediaServerHttpClient(
      baseUrl: '${connection.baseUrl}$pleyaProtocolPrefix',
      defaultHeaders: const {'Accept': 'application/json', 'Content-Type': 'application/json'},
      client: httpClientFactory?.call(),
    );
    final client = PleyaServerClient._(
      session:
          session ??
          PleyaServerSession(connection: connection, auth: authService, onTokensRotated: onConnectionUpdated),
      ownsSession: session == null && !sessionOutlivesClient,
      http: newHttp(),
      newHttp: newHttp,
    );
    client._registerArtworkAuthorization();
    return client;
  }

  /// Told when the signed-in role changed, so authority watchers see it.
  set onRoleChanged(void Function()? listener) => _session.onRoleChanged = listener;

  @override
  final PleyaServerSession _session;
  @override
  final MediaServerHttpClient _http;

  /// For the one request that may outlive this client: giving a stream session
  /// back after a profile switch.
  @override
  final MediaServerHttpClient Function() _newHttp;
  final bool _ownsSession;
  @override
  bool _closed = false;

  /// The session that holds this connection's token chain.
  PleyaServerSession get tokenSession => _session;

  @override
  final PleyaServerCursorLedger _cursors = PleyaServerCursorLedger();

  @override
  final PleyaServerWatchLedger _watchLedger = PleyaServerWatchLedger();

  /// Personal facts use this account's existing session; never a library cache.
  MemorySyncTransport assistantMemoryTransport({required bool Function() isCurrent}) =>
      _PleyaMemoryTransport(this, isCurrent);

  bool get supportsSecurePush =>
      wireCapabilities.pushNotifications && Uri.tryParse(connection.baseUrl)?.scheme == 'https';

  Future<void> registerPushInstallation(
    String id, {
    required String token,
    required String environment,
    required String locale,
    required bool movies,
    required bool episodes,
    String? contentKey,
  }) async {
    if (!supportsSecurePush || _offlineMode || _closed) {
      throw StateError('Push registration unavailable');
    }
    await _adminSend(
      'PUT',
      '/users/me/push-installations/${Uri.encodeComponent(id)}',
      followRedirects: false,
      body: {
        'device_token': token,
        'environment': environment,
        'locale': locale,
        'movies': movies,
        'episodes': episodes,
        // The body is closed: only a server that announced the field gets it.
        if (contentKey != null && wireCapabilities.pushRichContent) 'content_key': contentKey,
      },
    );
  }

  Future<void> removePushInstallation(String id) async {
    if (_offlineMode || _closed) throw StateError('Push registration unavailable');
    // A server without push routes answers `library.not_found`: there is no
    // installation to withdraw, which is what the caller wanted.
    await _adminSend('DELETE', '/users/me/push-installations/${Uri.encodeComponent(id)}', absentIsDone: true);
  }

  /// Withdraws every push installation of this session
  /// (`DELETE /users/me/push-installations`), so no client-side record of ids
  /// has to be complete. A server from before that route answers 404 or 405;
  /// then only [knownIds] can be withdrawn, one by one, and any other id this
  /// session once registered stays until the session ends.
  Future<void> withdrawPush({List<String> knownIds = const []}) async {
    if (_offlineMode || _closed) throw StateError('Push registration unavailable');
    final missingRoute = await _adminSend('DELETE', '/users/me/push-installations', passStatuses: const {404, 405});
    if (missingRoute == null) return;
    for (final id in knownIds) {
      await removePushInstallation(id);
    }
  }

  /// Ends this session on the server (`POST /auth/logout`); its push
  /// installations go with it. A server without sessions answers 404, which
  /// the caller treats like any other failure.
  Future<void> logout() async {
    if (_offlineMode || _closed) throw StateError('Logout unavailable');
    await _adminSend('POST', '/auth/logout');
  }

  bool _offlineMode = false;
  bool _identityCapabilitiesKnown = false;
  @override
  bool get identityCapabilitiesKnown => _identityCapabilitiesKnown;
  @override
  String get externalIdentitySource =>
      !_identityCapabilitiesKnown ? 'unknown' : (wireCapabilities.appliedExternalIdentity ? 'applied' : 'legacy');

  /// Unqualified stored numbers need an explicitly old server, never unknown info.
  bool get usesLegacyExternalIdentity => _identityCapabilitiesKnown && !wireCapabilities.appliedExternalIdentity;

  bool canUseStoredExternalIds(MediaItem item) => hasAppliedExternalIds(item) || usesLegacyExternalIdentity;
  ServerCapabilities _capabilities = PleyaServerCapabilityResolver.unknown;
  PleyaCapabilities _wireCapabilities = PleyaCapabilities.unknown;

  @override
  PleyaServerConnection get connection => _session.connection;

  /// Let a revoked session spend its stored refresh token one more time.
  /// Only ever driven by an explicit user action; see
  /// [PleyaServerSession.retryAfterRejection] for why a timer must not call
  /// this.
  void retrySessionAfterRejection() => _session.retryAfterRejection();

  /// Raw protocol capabilities as the server last reported them. The client's
  /// own calls gate on this; [capabilities] is the app-facing translation and
  /// is narrower by design.
  @override
  PleyaCapabilities get wireCapabilities => _wireCapabilities;

  @override
  ServerId get serverId => ServerId(connection.serverId);

  /// The connection row id. Cache rows key on this rather than on the server
  /// id so two connections to the same server (a rare but legal setup) do not
  /// share cached answers.
  @override
  String get scopedServerId => connection.id;

  @override
  String? get serverName => connection.serverName;

  @override
  MediaBackend get backend => MediaBackend.pleyaServer;

  @override
  ServerCapabilities get capabilities => _capabilities;

  @override
  ApiCache get cache => PleyaServerApiCache.instance;

  @override
  bool get isOfflineMode => _offlineMode;

  @override
  void setOfflineMode(bool offline) => _offlineMode = offline;

  /// The protocol has no server-side watched threshold. 90% matches what both
  /// other backends use, so the same title crosses the line at the same place
  /// on every server a profile can reach, and it is the same fraction the
  /// server falls back to when a report carries no `completed`.
  @override
  double get watchedThreshold => 0.9;

  /// A stopped report past the threshold carries `completed: true`, and the
  /// server marks the item watched from it. The in-player auto-scrobble must
  /// therefore not also call [markWatched]: that would be a second explicit
  /// action, a second revision, and on a tracker a second scrobble.
  @override
  bool get marksWatchedOnPlaybackStopped => wireCapabilities.watchState;

  /// The access token as a header, never as a query parameter.
  ///
  /// The player uses this only when the server has no stream sessions or none
  /// could be opened; otherwise [getPlaybackInitialization] hands it a stream
  /// session cookie in [PlaybackInitializationResult.streamHeaders], which,
  /// unlike this token, does not expire while the film plays.
  ///
  /// mpv can set headers, so the stream token that exists for players that
  /// cannot stays out of this path: a credential that never enters a URL never
  /// enters a log, a referrer or a shell history either.
  ///
  /// The value is whatever the session last minted. That is not a cache with a
  /// staleness problem: every progress report during playback goes through the
  /// authorised path, so the header the player would be handed on a reopen is
  /// at most one report old. Before the first request there is nothing to hand
  /// over, and [getPlaybackInitialization] awaits a token precisely so the URL
  /// it returns is openable straight away.
  @override
  Map<String, String> get streamHeaders {
    if (_closed) return const {};
    final token = _session.cachedAccessToken;
    return token == null ? const {} : {'Authorization': 'Bearer $token'};
  }

  @override
  void close() {
    if (_closed) return;
    _closed = true;
    if (_ownsSession) _session.close();
    for (final held in _transcodeSessions.values) {
      held.timer.cancel();
    }
    _transcodeSessions.clear();
    _releaseAllStreamSessions();
    _unregisterArtworkAuthorization();
    _http.close();
  }

  @override
  Future<void> closeGracefully({Duration drainTimeout = const Duration(seconds: 2)}) async {
    // The server reaps a forgotten session after a minute, but a client that
    // can say goodbye frees the transcoder at once.
    await Future.wait([
      _releaseAllTranscodeSessions(),
      _awaitReturnedStreamSessions(),
    ]).timeout(drainTimeout, onTimeout: () => const []);
    close();
  }

  /// Re-read `GET /info` and apply what it says.
  ///
  /// Public and unauthenticated, so this works even when the token is dead,
  /// which is what makes it usable as the first half of a health probe.
  Future<PleyaInfo?> refreshCapabilities() async {
    try {
      final response = await _http.get('/info', timeout: MediaServerTimeouts.jellyfinProbe);
      if (response.statusCode != 200) return null;
      final data = response.data;
      if (data is! Map<String, dynamic>) return null;
      final info = PleyaInfo.fromJson(data);
      if (!_identityCapabilitiesKnown ||
          _wireCapabilities.appliedExternalIdentity != info.capabilities.appliedExternalIdentity) {
        _recentExternalIds.clear();
      }
      _identityCapabilitiesKnown = true;
      _wireCapabilities = info.capabilities;
      _session.refreshAttemptSupported = info.capabilities.refreshAttempt;
      _capabilities = PleyaServerCapabilityResolver.resolve(info.capabilities);
      return info;
    } catch (e) {
      appLogger.d('PleyaServerClient: /info unavailable', error: e);
      return null;
    }
  }

  /// Reachable *and* the token still works.
  ///
  /// Two calls on purpose. `/info` is public, so a server that answers it while
  /// `/server` returns 401 is up with a dead session, and that is a different
  /// banner than a server that is down. Doing only the authenticated call would
  /// collapse the two into "offline".
  @override
  Future<HealthStatus> checkHealth() async {
    final info = await refreshCapabilities();
    if (info == null) return HealthStatus.offline;
    if (info.auth.setupRequired) {
      // The server was reset and has no owner again. Every stored token is
      // meaningless, and calling that "offline" would hide the one thing the
      // user has to do about it.
      return HealthStatus.authError;
    }
    try {
      final response = await _authorizedGet('/server', timeout: MediaServerTimeouts.jellyfinProbe);
      if (response.statusCode == 401 || response.statusCode == 403) return HealthStatus.authError;
      if (response.statusCode >= 400) return HealthStatus.offline;
      final data = response.data;
      if (data is Map<String, dynamic>) {
        final detail = PleyaServerDetail.fromJson(data);
        if (detail.name.isNotEmpty && detail.name != connection.serverName) {
          appLogger.i('PleyaServerClient: server renamed to ${detail.name}');
        }
      }
      if (_wireCapabilities.users) await _refreshRole();
      return HealthStatus.online;
    } on MediaServerAuthException catch (e) {
      return _provesSignedOut(e) ? HealthStatus.authError : HealthStatus.offline;
    } catch (_) {
      return HealthStatus.offline;
    }
  }

  /// Re-read the signed-in user's role, so a promotion or demotion on the
  /// server reaches the client's authority checks without a re-login. Best
  /// effort: a failed read keeps the last known role, and the server checks
  /// the role on every admin request anyway. True when the role now held
  /// is what the server just said, so a write that needs the current role
  /// can refuse on false.
  @override
  Future<bool> _refreshRole() async {
    try {
      final response = await _authorizedGet('/users/me', timeout: MediaServerTimeouts.jellyfinProbe);
      if (response.statusCode == 404) {
        // The account is gone: whatever role it had no longer applies.
        await _session.adoptRole('');
        return true;
      }
      final data = response.data;
      if (response.statusCode != 200 || data is! Map<String, dynamic>) return false;
      await _session.adoptRole(PleyaUser.fromJson(data).role);
      return true;
    } catch (e) {
      appLogger.d('PleyaServerClient: /users/me unavailable', error: e);
      return false;
    }
  }

  /// Whether [error] is evidence that the session is actually gone, as opposed
  /// to evidence that this attempt did not work.
  ///
  /// [MediaServerAuthException] is a family, and minting a token throws more
  /// than rejections: a rate limiter saying "later", a proxy answering the
  /// refresh with an HTML page, a wire-contract mismatch, a 409. Catching the
  /// family and calling all of it `authError` is what put "Sessie verlopen"
  /// over a server that was merely throttled. Plex and Jellyfin already gate on
  /// a proven 401 or 403; this brings Pleya Server in line.
  static bool _provesSignedOut(MediaServerAuthException error) => switch (error) {
    // Throttled. Retrying later is exactly right, and telling someone to sign
    // in again does nothing for them.
    PleyaRateLimitedException() => false,
    // No token at all. Nothing to retry, only a sign-in helps.
    PleyaNoStoredCredentialsException() => true,
    // Pleya's own verdict, both of them carrying a protocol code.
    PleyaRefreshChainRevokedException() => true,
    PleyaAuthRejectedException() => true,
    // Anything else: a 409 conflict, a refresh answer that was not the
    // contract, a bare 401 from a box in between. None of those is proof.
    _ => false,
  };

  @override
  Future<bool> isHealthy() async => (await checkHealth()) == HealthStatus.online;

  @override
  Future<String?> getMachineIdentifier() async {
    final info = await refreshCapabilities();
    return info?.serverId ?? (connection.serverId.isEmpty ? null : connection.serverId);
  }

  // ---------------------------------------------------------------------------
  // The authorized request path
  // ---------------------------------------------------------------------------

  /// GET an authenticated protocol path, minting a token when needed and
  /// retrying exactly once on a 401.
  ///
  /// The single retry is not a general-purpose backoff. It covers one specific
  /// case: a server that restarted and dropped its signing key, which makes a
  /// token the session still believes in come back rejected. Retrying more than
  /// once would turn a genuinely revoked chain into a loop.
  @override
  Future<MediaServerResponse> _authorizedGet(
    String path, {
    Map<String, dynamic>? queryParameters,
    Duration? timeout,
    AbortController? abort,
  }) async {
    final response = await _http.get(
      path,
      queryParameters: queryParameters,
      headers: await _session.authHeaders(),
      timeout: timeout,
      abort: abort,
    );
    if (response.statusCode != 401) return response;
    _session.invalidateAccessToken();
    return _http.get(
      path,
      queryParameters: queryParameters,
      headers: await _session.authHeaders(),
      timeout: timeout,
      abort: abort,
    );
  }

  /// One attempt at a subtitle. The limit sits above the server's 30 s answer,
  /// so a slow track ends in a repeat and not in a timeout on this side.
  @override
  Future<MediaServerResponse> _getSubtitle(String subtitleId, AbortController abort) => _authorizedGet(
    '/subtitles/${Uri.encodeComponent(subtitleId)}',
    timeout: const Duration(seconds: 40),
    abort: abort,
  );

  /// POST a protocol path with a JSON body and hand back its JSON object.
  ///
  /// A failed write throws. Offline mode is the one quiet case and answers null,
  /// because nothing was attempted. A non-2xx answer and a transport failure
  /// both reach the caller as a [MediaServerHttpException] (the same one Jellyfin's
  /// `throwIfHttpError` raises), so a progress report that did not land is a
  /// failure the playback tracker and its offline queue can see, instead of a
  /// success that left no trace (backlog 24.3). A body that is not an object
  /// still answers null: the write landed, only the echo is unreadable.
  ///
  /// A caller that wants the old "null on any failure" reading wraps the call;
  /// see the stream-token mint.
  @override
  Future<Map<String, dynamic>?> _postJson(String path, Map<String, dynamic> body) async {
    if (_offlineMode) return null;
    var response = await _http.post(
      path,
      body: jsonEncode(body),
      headers: await _session.authHeaders(),
      timeout: MediaServerTimeouts.interactive,
    );
    if (response.statusCode == 401) {
      _session.invalidateAccessToken();
      response = await _http.post(
        path,
        body: jsonEncode(body),
        headers: await _session.authHeaders(),
        timeout: MediaServerTimeouts.interactive,
      );
    }
    if (response.statusCode >= 400) {
      final error = PleyaError.tryParse(response.data);
      appLogger.d('PleyaServerClient: POST $path -> ${response.statusCode} ${error?.code ?? ''}');
      throwIfHttpError(response);
    }
    return _asObject(path, response);
  }

  Map<String, dynamic>? _asObject(String path, MediaServerResponse response) {
    final data = response.data;
    return data is Map<String, dynamic> ? data : null;
  }

  /// GET a protocol path and hand back its JSON object, or null.
  ///
  /// Null covers three cases the callers treat the same way: offline mode, a
  /// non-2xx answer, and a body that is not an object. A caller that has to
  /// tell them apart uses [_authorizedGet] directly, which is what
  /// [checkHealth] does.
  @override
  Future<Map<String, dynamic>?> _getJson(
    String path, {
    Map<String, dynamic>? queryParameters,
    Duration? timeout,
    AbortController? abort,
  }) async => (await _getJsonDetailed(path, queryParameters: queryParameters, timeout: timeout, abort: abort)).json;

  /// Like [_getJson], but also says which protocol error code a failed answer
  /// carried. A caller that must tell "this cursor is stale" from "the network
  /// is down" needs the code; everyone else keeps reading null as failure.
  @override
  Future<({Map<String, dynamic>? json, String? errorCode, bool unanswered})> _getJsonDetailed(
    String path, {
    Map<String, dynamic>? queryParameters,
    Duration? timeout,
    AbortController? abort,
  }) async {
    if (_offlineMode) return (json: null, errorCode: null, unanswered: false);
    try {
      final response = await _authorizedGet(path, queryParameters: queryParameters, timeout: timeout, abort: abort);
      if (response.statusCode >= 400) {
        final error = PleyaError.tryParse(response.data);
        appLogger.d('PleyaServerClient: $path -> ${response.statusCode} ${error?.code ?? ''}');
        return (json: null, errorCode: error?.code, unanswered: response.statusCode != 404);
      }
      final data = response.data;
      // A page instead of JSON, a proxy's sign-in say, says nothing either.
      final json = data is Map<String, dynamic> ? data : null;
      return (json: json, errorCode: null, unanswered: json == null);
    } catch (e) {
      appLogger.d('PleyaServerClient: $path failed', error: e);
      return (json: null, errorCode: null, unanswered: true);
    }
  }
}
