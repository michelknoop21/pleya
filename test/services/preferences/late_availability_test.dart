import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/profiles/profile.dart';
import 'package:pleya/services/base_shared_preferences_service.dart';
import 'package:pleya/services/icloud_sync_service.dart';
import 'package:pleya/services/preferences/preference_mutation.dart';
import 'package:pleya/services/preferences/preference_sync_coordinator.dart';
import 'package:pleya/services/preferences/preference_transport.dart';
import 'package:pleya/services/settings_service.dart';
import 'package:pleya/services/storage_service.dart';

import '../../test_helpers/prefs.dart';
import 'fake_transport.dart';

/// The native side looks the iCloud account up on a background queue, so its
/// answer can arrive seconds after the question while the app keeps running.
/// Not known yet must never be acted on as signed out, nor as ready.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const subtitle = 'subtitle_font_size';

  setUp(() {
    resetSharedPreferencesForTest();
    SettingsService.resetForTesting();
  });

  String record(String type, Object value, int at, String device) =>
      json.encode({'type': type, 'value': value, 't': at, 'd': device});

  Object? valueIn(Map<String, String> store, String key) => (json.decode(store[key]!) as Map)['value'];

  group('start-up over the real channel', () {
    const channel = MethodChannel('com.pleya/icloud_kvs');
    const events = MethodChannel('com.pleya/icloud_kvs/events');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    tearDown(() {
      ICloudSyncService.debugReset();
      messenger.setMockMethodCallHandler(channel, null);
      messenger.setMockMethodCallHandler(events, null);
    });

    test('a late yes loses neither the write made while waiting nor what the store holds', () async {
      const ns = '__pleya_pref_v2/global/';
      final kvs = {
        '$ns$subtitle': record('int', 30, 1000, 'appletv'),
        '${ns}seek_time_small': record('int', 5, 1000, 'appletv'),
      };
      final calls = <String>[];
      final gate = Completer<bool>();
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        switch (call.method) {
          case 'isAvailable':
            return gate.future;
          case 'getAll':
            return Map<String, String>.from(kvs);
          case 'set':
            final args = call.arguments as Map;
            kvs[args['key'] as String] = args['value'] as String;
        }
        return null;
      });
      messenger.setMockMethodCallHandler(events, (_) async => null);

      final settings = await SettingsService.getInstance();
      final storage = await StorageService.getInstance();
      await settings.write(SettingsService.icloudSyncEnabled, true);
      ICloudSyncService.debugForceSupported = true;
      final starting = ICloudSyncService.start(settings: settings, storage: storage);
      while (!calls.contains('isAvailable')) {
        await Future<void>.delayed(Duration.zero);
      }

      await settings.write(SettingsService.subtitleFontSize, 47);
      await pumpEventQueue();
      expect(calls.toSet(), {'isAvailable'}, reason: 'the store is neither read nor written before the answer');
      expect(ICloudSyncService.instance!.status.value.availability, PreferenceSyncAvailability.unknown);

      gate.complete(true);
      await starting;
      await pumpEventQueue();

      expect(settings.read(SettingsService.subtitleFontSize), 47);
      expect(valueIn(kvs, '$ns$subtitle'), 47);
      expect(settings.prefs.getInt('seek_time_small'), 5, reason: 'what only the store held comes in');
      expect(valueIn(kvs, '${ns}seek_time_small'), 5);
    });
  });

  group('the coordinator', () {
    final profile = plexHomeProfileId(
      accountConnectionId: 'conn',
      homeUserUuid: '6f1d2b3c-4e5a-4b7c-8d9e-0f1a2b3c4d5e',
    );
    late SettingsService settings;
    late _LateTransport transport;
    var enabled = true;

    Future<PreferenceSyncCoordinator> build() async {
      enabled = true;
      settings = await SettingsService.getInstance();
      transport = _LateTransport();
      final c = PreferenceSyncCoordinator(
        prefs: settings.prefs,
        activeProfileId: () => profile,
        enabled: () => enabled,
        deviceId: 'macbook',
        transport: transport,
      );
      await c.refreshAvailability();
      return c;
    }

    tearDown(() => BaseSharedPreferencesService.onMutation = null);

    test('an answer that lands after sync was switched off leaves it off', () async {
      for (final signedIn in [true, false]) {
        final c = await build();
        transport
          ..available = signedIn
          ..gate = Completer<void>();

        final asking = c.refreshAvailability();
        enabled = false;
        await c.refreshAvailability();
        transport.gate!.complete();
        await asking;

        expect(c.status.value.availability, PreferenceSyncAvailability.disabled, reason: 'signed in: $signedIn');
      }
    });

    test('nothing is sent between an account change and the turn that handles it', () async {
      const s1 = 'plex-home-plex.e434272903092b4e-f870c16b61268c50';
      const s2 = 'plex-home-plex.e434272903092b4e-a870c16b61268c51';
      const languages = 'pleya_profile_language_preferences';
      final c = await build();
      final cloudKey = c.cloudKeyFor(languages)!;
      final accountA = json.encode({
        s1: {'audio': 'nl', 'u': 5000},
      });
      await settings.prefs.setString(languages, accountA);
      await c.apply(PreferenceMutation.set(languages, accountA));

      // Account B: an older choice for s1. Its answer takes a while.
      transport.store
        ..clear()
        ..[cloudKey] = record(
          'string',
          json.encode({
            s1: {'audio': 'en', 'u': 1000},
          }),
          1000,
          'other-device',
        );
      transport.writes.clear();
      transport.gate = Completer<void>();
      final handling = c.handleRemoteChange(const RemotePreferenceChange(reason: RemoteChangeReason.accountChanged));

      final edited = json.encode({
        s1: {'audio': 'nl', 'u': 5000},
        s2: {'audio': 'de', 'u': 6000},
      });
      await settings.prefs.setString(languages, edited);
      await c.apply(PreferenceMutation.set(languages, edited));
      expect(transport.writes, isEmpty, reason: "account A's s1 would overwrite account B's");

      transport.gate!.complete();
      await handling;

      final stored = json.decode(valueIn(transport.store, cloudKey)! as String) as Map;
      expect(stored[s1], {'audio': 'en', 'u': 1000}, reason: "account B's own choice survives");
      expect(stored[s2], {'audio': 'de', 'u': 6000}, reason: 'the edit made while waiting is sent afterwards');
      expect(json.decode(settings.prefs.getString(languages)!), stored);
    });
  });
}

/// Answers availability only once the test opens the gate.
class _LateTransport extends FakeTransport {
  Completer<void>? gate;

  @override
  Future<bool> isAvailable() async {
    await gate?.future;
    return super.isAvailable();
  }
}
