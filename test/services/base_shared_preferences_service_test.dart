import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';

import '../test_helpers/prefs.dart';

/// Fails the first read, then works.
base class _FailsOncePlatform extends InMemorySharedPreferencesAsync {
  _FailsOncePlatform() : super.empty();
  bool _failed = false;

  @override
  Future<Map<String, Object>> getPreferences(GetPreferencesParameters parameters, SharedPreferencesOptions options) {
    if (!_failed) {
      _failed = true;
      throw StateError('test: store not reachable');
    }
    return super.getPreferences(parameters, options);
  }
}

void main() {
  setUp(() {
    resetSharedPreferencesForTest();
    SettingsService.resetForTesting();
  });

  test('callers that arrive during loading get the loaded instance', () async {
    final first = SettingsService.getInstance();
    final second = SettingsService.getInstance();

    // The second one used to return first, with nothing loaded.
    final settings = await second;
    expect(settings.read(SettingsService.seekTimeSmall), 10);
    expect(await first, same(settings));
  });

  test('a failed load leaves no half instance behind and the next call works', () async {
    SharedPreferencesAsyncPlatform.instance = _FailsOncePlatform();

    await expectLater(SettingsService.getInstance(), throwsStateError);
    expect(SettingsService.instanceOrNull, isNull);

    final settings = await SettingsService.getInstance();
    expect(settings.read(SettingsService.seekTimeSmall), 10);
  });
}
