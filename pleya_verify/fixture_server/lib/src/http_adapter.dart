import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import 'fixtures/named_fixtures.dart';
import 'jellyfin_fake_server.dart';
import 'ollama_fake_server.dart';
import 'pleya_fake_server.dart';
import 'seerr_fake_server.dart';
import 'tautulli_fake_server.dart';
import 'tmdb_fake_server.dart';

/// A real, loopback-only `dart:io` HTTP server around a [PleyaFakeServer]:
/// `/pleya/v1/*` goes straight to [PleyaFakeServer.handle], `/__verify/*` is
/// a separate control plane for scenario setup/mutation/assertion,
/// `/seerr/*` goes to [SeerrFakeServer.handle], and `/tautulli/*` goes to
/// [TautulliFakeServer.handle] — two further, unrelated fake services on the
/// same loopback port, exactly what a scenario's Seerr/Tautulli settings
/// screens are pointed at (`http://127.0.0.1:<port>/seerr`,
/// `http://127.0.0.1:<port>/tautulli`).
///
/// Auth is a single, unambiguous contract: [controlToken] is required as
/// `Authorization: Bearer <token>` on every `/__verify/*` request. The
/// `/pleya/v1/*` surface has its own, entirely separate bearer contract
/// (`at-N` access tokens minted by `POST /auth/refresh`) — the control token
/// is never accepted there, and vice versa.
class FixtureHttpServer {
  FixtureHttpServer({
    required this.server,
    required this.controlToken,
    SeerrFakeServer? seerr,
    TmdbFakeServer? tmdb,
    TautulliFakeServer? tautulli,
    JellyfinFakeServer? jellyfin,
  }) : jellyfin = jellyfin ?? JellyfinFakeServer(),
       seerr = seerr ?? SeerrFakeServer(),
       tmdb = tmdb ?? TmdbFakeServer(),
       tautulli = tautulli ?? TautulliFakeServer();

  final PleyaFakeServer server;
  final String controlToken;
  final SeerrFakeServer seerr;
  final TmdbFakeServer tmdb;
  final TautulliFakeServer tautulli;
  final JellyfinFakeServer jellyfin;
  final OllamaFakeServer _ollama = OllamaFakeServer();
  final _modelResponses = <Future<void>>{};

  HttpServer? _bound;

  int get port => _bound?.port ?? 0;

  static String generateControlToken() {
    final random = Random.secure();
    return base64Url.encode(List<int>.generate(24, (_) => random.nextInt(256)));
  }

  Future<void> start({int port = 0}) async {
    _bound = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
    _bound!.listen(_handle);
  }

  Future<void> stop() async {
    _ollama.holdAurora(false);
    await Future.wait(_modelResponses.toList());
    await _bound?.close(force: true);
    _bound = null;
  }

  Future<void> _handle(HttpRequest request) async {
    try {
      if (request.uri.path.startsWith('/__verify')) {
        await _handleControlPlane(request);
      } else if (request.uri.path.startsWith('/seerr')) {
        await _handleSeerrApi(request);
      } else if (request.uri.path.startsWith('/tmdb')) {
        await _handleTmdbApi(request);
      } else if (request.uri.path.startsWith('/tautulli')) {
        await _handleTautulliApi(request);
      } else if (request.uri.path.startsWith('/jellyfin')) {
        await _handleJellyfinApi(request);
      } else if (request.uri.path.startsWith('/api/') || request.uri.path == '/v1/chat/completions') {
        await _handleOllamaApi(request);
      } else {
        await _handlePleyaApi(request);
      }
    } catch (e) {
      try {
        request.response.statusCode = HttpStatus.internalServerError;
        request.response.write(jsonEncode({'error': '$e'}));
        await request.response.close();
      } catch (_) {}
    }
  }

  Future<void> _handleOllamaApi(HttpRequest request) async {
    server.requests.add(request.uri.path);
    final body = await utf8.decoder.bind(request).join();
    final response = () async {
      final result = await _ollama.handle(http.Request(request.method, request.requestedUri)..body = body);
      request.response.statusCode = result.statusCode;
      result.headers.forEach((name, value) => request.response.headers.set(name, value));
      request.response.add(result.bodyBytes);
      await request.response.close();
    }();
    _modelResponses.add(response);
    try {
      await response;
    } finally {
      _modelResponses.remove(response);
    }
  }

  Future<void> _handlePleyaApi(HttpRequest request) async {
    final body = await utf8.decoder.bind(request).join();
    final outbound = http.Request(request.method, request.requestedUri)..body = body;
    request.headers.forEach((name, values) {
      if (values.isNotEmpty) outbound.headers[name] = values.first;
    });

    http.Response response;
    try {
      response = await server.handle(outbound);
    } on PleyaFakeServerUnreachable {
      request.response.statusCode = HttpStatus.badGateway;
      await request.response.close();
      return;
    }

    request.response.statusCode = response.statusCode;
    response.headers.forEach((name, value) => request.response.headers.set(name, value));
    request.response.add(response.bodyBytes);
    await request.response.close();
  }

  Future<void> _handleJellyfinApi(HttpRequest request) async {
    server.requests.add('${request.uri.path}?${request.uri.query}');
    final body = await utf8.decoder.bind(request).join();
    final response = await jellyfin.handle(http.Request(request.method, request.requestedUri)..body = body);
    request.response.statusCode = response.statusCode;
    response.headers.forEach((name, value) => request.response.headers.set(name, value));
    request.response.add(response.bodyBytes);
    await request.response.close();
  }

  Future<void> _handleSeerrApi(HttpRequest request) async {
    final body = await utf8.decoder.bind(request).join();
    final outbound = http.Request(request.method, request.requestedUri)..body = body;
    request.headers.forEach((name, values) {
      if (values.isNotEmpty) outbound.headers[name] = values.first;
    });

    final response = await seerr.handle(outbound);
    request.response.statusCode = response.statusCode;
    response.headers.forEach((name, value) => request.response.headers.set(name, value));
    request.response.add(response.bodyBytes);
    await request.response.close();
  }

  Future<void> _handleTmdbApi(HttpRequest request) async {
    final outbound = http.Request(request.method, request.requestedUri);
    request.headers.forEach((name, values) {
      if (values.isNotEmpty) outbound.headers[name] = values.first;
    });
    final response = await tmdb.handle(outbound);
    request.response.statusCode = response.statusCode;
    response.headers.forEach((name, value) => request.response.headers.set(name, value));
    request.response.add(response.bodyBytes);
    await request.response.close();
  }

  Future<void> _handleTautulliApi(HttpRequest request) async {
    final body = await utf8.decoder.bind(request).join();
    final outbound = http.Request(request.method, request.requestedUri)..body = body;
    request.headers.forEach((name, values) {
      if (values.isNotEmpty) outbound.headers[name] = values.first;
    });

    final response = await tautulli.handle(outbound);
    request.response.statusCode = response.statusCode;
    response.headers.forEach((name, value) => request.response.headers.set(name, value));
    request.response.add(response.bodyBytes);
    await request.response.close();
  }

  Future<void> _handleControlPlane(HttpRequest request) async {
    final auth = request.headers.value(HttpHeaders.authorizationHeader);
    if (auth != 'Bearer $controlToken') {
      request.response.statusCode = HttpStatus.unauthorized;
      await request.response.close();
      return;
    }

    switch (request.uri.path) {
      case '/__verify/reset':
        _ollama.holdAurora(false);
        server.reset();
        seerr.reset();
        tautulli.reset();
        jellyfin.reset();
        await _json(request, {'ok': true});
      case '/__verify/requests':
        final since = int.tryParse(request.uri.queryParameters['since'] ?? '') ?? 0;
        await _json(request, {'requests': server.requests.skip(since).toList(), 'total': server.requests.length});
      case '/__verify/state':
        await _json(request, {
          'requestCount': server.requests.length,
          'libraryCount': server.libraries.length,
          'itemCount': server.items.length,
          'snapshotHash': _snapshotHash(),
          'setupCode': server.setupCode,
          'seededIds': server.seededIds,
        });
      case '/__verify/seed':
        final seedWatch = Stopwatch()..start();
        void milestone(String stage) {
          try {
            stderr.writeln(
              jsonEncode({
                'verify_fixture': 'seed',
                'stage': stage,
                'elapsed_ms': seedWatch.elapsedMilliseconds,
                'at_utc': DateTime.now().toUtc().toIso8601String(),
              }),
            );
          } catch (_) {
            // Diagnostic output must never change the control-plane result.
          }
        }
        milestone('seed_received');
        final body = await _readJsonBody(request);
        milestone('seed_body_read');
        final fixture = body['fixture'] as String?;
        if (fixture == null ||
            !applyNamedFixture(server, fixture, seerr: seerr, tautulli: tautulli, jellyfin: jellyfin)) {
          request.response.statusCode = HttpStatus.badRequest;
          await _json(request, {'error': 'unknown fixture', 'fixture': fixture});
          return;
        }
        milestone('seed_applied');
        await _json(request, {'ok': true, 'fixture': fixture});
        milestone('seed_response_closed');
      case '/__verify/add_episode':
        final body = await _readJsonBody(request);
        final parentId = body['parent_id'] as String?;
        final id = parentId == null
            ? null
            : server.addEpisode(
                parentId: parentId,
                title: body['title'] as String?,
                durationMs: (body['duration_ms'] as num?)?.toInt(),
              );
        if (id == null) {
          request.response.statusCode = HttpStatus.notFound;
          await _json(request, {'error': 'unknown parent_id', 'parent_id': parentId});
          return;
        }
        await _json(request, {'ok': true, 'id': id});
      case '/__verify/add_movie':
        final body = await _readJsonBody(request);
        final libraryId = body['library_id'] as String?;
        final id = libraryId == null ? null : server.addMovie(libraryId: libraryId, title: body['title'] as String?);
        if (id == null) {
          request.response.statusCode = HttpStatus.notFound;
          await _json(request, {'error': 'unknown library_id', 'library_id': libraryId});
          return;
        }
        await _json(request, {'ok': true, 'id': id});
      case '/__verify/mark_watched':
        final body = await _readJsonBody(request);
        final itemId = body['item_id'] as String?;
        if (itemId == null || !server.items.containsKey(itemId)) {
          request.response.statusCode = HttpStatus.notFound;
          await _json(request, {'error': 'unknown item_id', 'item_id': itemId});
          return;
        }
        server.markWatched(itemId);
        await _json(request, {'ok': true});
      case '/__verify/expire_session':
        server.rejectCurrentAccessTokens = true;
        await _json(request, {'ok': true});
      case '/__verify/fail_next':
        final body = await _readJsonBody(request);
        server.queueFailure(
          pathPrefix: body['path_prefix'] as String?,
          status: (body['status'] as num?)?.toInt() ?? 500,
          errorCode: body['error_code'] as String? ?? 'storage.unavailable',
        );
        await _json(request, {'ok': true});
      case '/__verify/offline':
        // Sustained, unlike fail_next: every Pleya request answers the way
        // `unreachable` does until a second call with `enabled: false`.
        final body = await _readJsonBody(request);
        server.unreachable = body['enabled'] != false;
        await _json(request, {'ok': true, 'offline': server.unreachable});
      case '/__verify/latency':
        final body = await _readJsonBody(request);
        // Narrow model timing control for the real TV result-insertion test.
        // Without this optional flag, the existing ms/count behavior is exact.
        if (body.containsKey('ollama_hold_aurora')) {
          final hold = body['ollama_hold_aurora'];
          if (hold is! bool) {
            request.response.statusCode = HttpStatus.badRequest;
            await _json(request, {'error': 'ollama_hold_aurora must be a bool'});
            return;
          }
          _ollama.holdAurora(hold);
          await _json(request, {'ok': true});
          return;
        }
        server.queueLatency(
          Duration(milliseconds: (body['ms'] as num?)?.toInt() ?? 0),
          count: (body['count'] as num?)?.toInt() ?? 1,
          pathPrefix: body['path_prefix'] as String?,
        );
        await _json(request, {'ok': true});
      case '/__verify/jellyfin_deletes':
        // An assertion, not a mutation: answers ok only when the app sent
        // exactly these `DELETE /Items/{id}` requests, in this order, so a
        // `fixture_mutate` step fails the scenario on any other set.
        final body = await _readJsonBody(request);
        final expected = [for (final id in (body['items'] as List? ?? const [])) '$id'];
        final matches =
            expected.length == jellyfin.deletes.length &&
            [for (var i = 0; i < expected.length; i++) expected[i] == jellyfin.deletes[i]].every((m) => m);
        if (!matches) request.response.statusCode = HttpStatus.conflict;
        await _json(request, {'ok': matches, 'deletes': jellyfin.deletes, 'expected': expected});
      case '/__verify/echo':
        // Test-support only: hands the caller's own body back verbatim
        // (merged under `ok: true`). Nothing in this fixture reads or
        // stores it. Exists so a `fixture_mutate` scenario/test can exercise
        // an arbitrarily-shaped response — including a credential-shaped
        // one — without needing a real op that happens to echo one back.
        final body = await _readJsonBody(request);
        await _json(request, {'ok': true, ...body});
      default:
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
    }
  }

  Future<Map<String, dynamic>> _readJsonBody(HttpRequest request) async {
    final raw = await utf8.decoder.bind(request).join();
    if (raw.isEmpty) return const {};
    final decoded = jsonDecode(raw);
    return decoded is Map ? decoded.cast<String, dynamic>() : const {};
  }

  /// Deterministic over library/item/watch-state content only — never
  /// `requests` (that's client-driven, not fixture state) — so two runs
  /// that seeded the same fixture and diverged only in *how* the client
  /// asked for it still hash equal.
  String _snapshotHash() {
    final sortedItems = {for (final key in server.items.keys.toList()..sort()) key: server.items[key]};
    final sortedWatchStates = {
      for (final key in server.watchStates.keys.toList()..sort()) key: server.watchStates[key],
    };
    final payload = jsonEncode({'items': sortedItems, 'libraries': server.libraries, 'watchStates': sortedWatchStates});
    return sha256.convert(utf8.encode(payload)).toString();
  }

  Future<void> _json(HttpRequest request, Map<String, Object?> body) async {
    request.response.headers.contentType = ContentType.json;
    request.response.write(jsonEncode(body));
    await request.response.close();
  }
}
