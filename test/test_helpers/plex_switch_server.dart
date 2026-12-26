import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pleya/services/plex_auth_service.dart';
import 'package:pleya/utils/media_server_http_client.dart';

/// Stands in for plex.tv's `/home/users/{uuid}/switch`: one PIN per user, and
/// a switch to make it unreachable. Signing in is there too, as whoever
/// [signsInAs] says, with the token `token-new`.
class PlexSwitchServer {
  PlexSwitchServer(this.pins);

  /// Null: the user has no PIN.
  final Map<String, String?> pins;
  bool reachable = true;

  /// Answers this instead, when set.
  int? status;
  int requests = 0;

  /// A token plex.tv no longer accepts.
  String? expiredToken;

  /// The account id behind the next sign-in; null answers without one.
  String? signsInAs;

  /// Whether the server list of a new sign-in arrives.
  bool servesResources = true;
  int signOuts = 0;

  /// Holds every answer back until it completes.
  Completer<void>? hold;
  int switches = 0;

  PlexAuthService service() => PlexAuthService.forTesting(http: MediaServerHttpClient(client: MockClient(_answer)));

  Future<http.Response> _answer(http.Request request) async {
    requests++;
    await hold?.future;
    if (!reachable) throw http.ClientException('no route to host');
    if (status != null) return http.Response('{}', status!, headers: _json);
    final segments = request.url.pathSegments;
    final token = request.headers['X-Plex-Token'] ?? request.url.queryParameters['X-Plex-Token'];
    if (expiredToken != null && token == expiredToken) {
      return http.Response('{}', 401, headers: _json);
    }
    http.Response ok(Object body) => http.Response(jsonEncode(body), 200, headers: _json);
    switch (segments.last) {
      case 'pins':
        return ok({'id': 7, 'code': 'code'});
      case '7':
        return ok({'authToken': 'token-new'});
      case 'user':
        // Always the same name and address: only the id tells accounts apart.
        return ok({'username': 'Plex', 'email': 'plex@example.com', 'uuid': ?signsInAs});
      case 'signout':
        signOuts++;
        return ok(const {});
      case 'resources':
        return servesResources ? ok(const []) : http.Response('{}', 500, headers: _json);
    }
    switches++;
    final uuid = segments[segments.length - 2];
    final pin = pins[uuid];
    if (pin != null && request.url.queryParameters['pin'] != pin) {
      return http.Response(
        jsonEncode({
          'errors': [
            {'code': 1041, 'message': 'Invalid PIN', 'status': 403},
          ],
        }),
        403,
        headers: _json,
      );
    }
    return http.Response(
      jsonEncode({
        'id': 1,
        'uuid': uuid,
        'title': uuid,
        'confirmed': true,
        'joinedAt': 0,
        'emailOnlyAuth': false,
        'hasPassword': true,
        'protected': pin != null,
        'thumb': '',
        'authToken': 'token-$uuid',
        'restricted': false,
        'home': true,
        'guest': false,
        'homeSize': 2,
        'homeAdmin': false,
        'maxHomeSize': 15,
        'twoFactorEnabled': false,
        'backupCodesCreated': false,
      }),
      201,
      headers: _json,
    );
  }

  static const _json = {'content-type': 'application/json'};
}
