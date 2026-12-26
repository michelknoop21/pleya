import 'dart:async';

/// These tests are run by hand or by their own workflow against a real server,
/// so the guard of `test/flutter_test_config.dart` does not apply here.
Future<void> testExecutable(FutureOr<void> Function() testMain) async => testMain();
