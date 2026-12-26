import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'test_helpers/local_network_only.dart';

/// Runs around every test file below `test/`, except `test/live/`, which has its
/// own. A test that tries to leave this machine fails, also when the code under
/// test takes the refusal for a server that is away.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  LocalNetworkOnly.install();
  tearDown(LocalNetworkOnly.expectStayedHome);
  tearDownAll(LocalNetworkOnly.expectStayedHome);
  await testMain();
}
