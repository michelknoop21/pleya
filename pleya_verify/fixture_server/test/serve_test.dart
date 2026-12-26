import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:test/test.dart';

/// The real `bin/serve.dart`: the server every scenario talks to.
void main() {
  test('it reports watch state as a real Pleya Server does, and answers what it reports', () async {
    final process = await Process.start(Platform.resolvedExecutable, ['run', 'bin/serve.dart']);
    addTearDown(process.kill);
    process.stderr.drain<void>();
    final line = await process.stdout.transform(utf8.decoder).transform(const LineSplitter()).first;
    final started = jsonDecode(line) as Map<String, dynamic>;
    Uri url(String path) => Uri.parse('http://127.0.0.1:${started['port']}$path');
    final control = {'authorization': 'Bearer ${started['controlToken']}', 'content-type': 'application/json'};

    final info = jsonDecode((await http.get(url('/pleya/v1/info'))).body) as Map<String, dynamic>;
    final capabilities = info['capabilities'] as Map<String, dynamic>;
    expect(capabilities['watch_state'], isTrue);
    expect(capabilities['watch_state_ownership'], isTrue);
    expect(capabilities['stream_sessions'], isTrue);

    await http.post(url('/__verify/seed'), headers: control, body: jsonEncode({'fixture': 'catalog.mixed.v1'}));
    final setup = await http.post(
      url('/pleya/v1/auth/setup'),
      headers: {'content-type': 'application/json'},
      body: jsonEncode({'setup_code': 'VERIFY-SETUP-CODE', 'username': 'owner', 'password': 'a-long-password'}),
    );
    expect(setup.statusCode, 200, reason: setup.body);
    final session = jsonDecode(setup.body) as Map<String, dynamic>;
    final headers = {'authorization': 'Bearer ${session['access_token']}', 'content-type': 'application/json'};
    final recent =
        jsonDecode((await http.get(url('/pleya/v1/hubs/recently_added'), headers: headers)).body)
            as Map<String, dynamic>;
    final item = (recent['items'] as List).cast<Map<String, dynamic>>().firstWhere((i) => i['kind'] == 'movie');

    final written = await http.post(
      url('/pleya/v1/watch-state'),
      headers: headers,
      body: jsonEncode({'item_id': item['id'], 'session_id': 's', 'position_ms': 60000, 'completed': false}),
    );
    expect(written.statusCode, 200);
    expect(jsonDecode(written.body), allOf(containsPair('revision', 1), containsPair('owned_by_this_session', true)));
    final read = jsonDecode((await http.get(url('/pleya/v1/items/${item['id']}'), headers: headers)).body) as Map;
    expect((read['user_state'] as Map)['position_ms'], 60000);

    final version = ((read['versions'] as List).first as Map)['id'];
    final opened = await http.post(
      url('/pleya/v1/auth/stream-session'),
      headers: headers,
      body: jsonEncode({'version_id': version}),
    );
    expect(opened.statusCode, 200);
    expect(opened.headers['set-cookie'], startsWith('pleya_ss_'));
  });
}
