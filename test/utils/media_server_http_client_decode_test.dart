import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pleya/exceptions/media_server_exceptions.dart';
import 'package:pleya/services/plex_auth_service.dart';
import 'package:pleya/utils/media_server_http_client.dart';

void main() {
  test('a sign-in answer that is cut off does not put its token in the error', () async {
    final service = PlexAuthService.forTesting(
      http: MediaServerHttpClient(
        client: MockClient(
          (_) async => http.Response(
            '{"id":1,"code":"geheimecode","authToken":"geheim-token',
            200,
            headers: {'content-type': 'application/json'},
          ),
        ),
      ),
    );
    addTearDown(service.dispose);

    for (final request in [service.createPin, () => service.checkPin(1), () => service.getUserInfo('x')]) {
      await expectLater(
        request(),
        throwsA(
          isA<MediaServerHttpException>().having(
            (e) => '$e',
            'log text',
            allOf(contains('Failed to decode'), isNot(contains('geheim'))),
          ),
        ),
      );
    }
  });
}
