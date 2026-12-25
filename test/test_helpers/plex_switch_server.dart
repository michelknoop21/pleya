import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pleya/services/plex_auth_service.dart';
import 'package:pleya/utils/media_server_http_client.dart';

/// Stands in for plex.tv's `/home/users/{uuid}/switch`: one PIN per user, and
/// a switch to make it unreachable.
class PlexSwitchServer {
  PlexSwitchServer(this.pins);

  /// Null: the user has no PIN.
  final Map<String, String?> pins;
  bool reachable = true;

  /// Answers this instead, when set.
  int? status;
  int requests = 0;

  PlexAuthService service() => PlexAuthService.forTesting(http: MediaServerHttpClient(client: MockClient(_answer)));

  Future<http.Response> _answer(http.Request request) async {
    requests++;
    if (!reachable) throw http.ClientException('no route to host');
    if (status != null) return http.Response('{}', status!, headers: _json);
    final segments = request.url.pathSegments;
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
