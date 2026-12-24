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
import 'package:pleya/services/track_preference_store.dart';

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
    const changed = RemotePreferenceChange(reason: RemoteChangeReason.accountChanged);
    const s1 = 'plex-home-plex.e434272903092b4e-f870c16b61268c50';
    const s2 = 'plex-home-plex.e434272903092b4e-a870c16b61268c51';
    const languages = 'pleya_profile_language_preferences';
    final profile = plexHomeProfileId(
      accountConnectionId: 'conn',
      homeUserUuid: '6f1d2b3c-4e5a-4b7c-8d9e-0f1a2b3c4d5e',
    );
    late SettingsService settings;
    late _LateTransport transport;
    var enabled = true;

    Future<PreferenceSyncCoordinator> build() async {
      enabled = true;
      resetSharedPreferencesForTest();
      SettingsService.resetForTesting();
      settings = await SettingsService.getInstance();
      transport = _LateTransport();
      final c = PreferenceSyncCoordinator(
        prefs: settings.prefs,
        activeProfileId: () => profile,
        enabled: () => enabled,
        deviceId: 'macbook',
        transport: transport,
        isServerIdPortable: (id) => id == 'plex',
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

    Future<void> choose(PreferenceSyncCoordinator c, String key, Object value) async {
      if (value is int) await settings.prefs.setInt(key, value);
      if (value is String) await settings.prefs.setString(key, value);
      await c.apply(PreferenceMutation.set(key, value));
    }

    void switchStore(Map<String, String> next) => transport.store
      ..clear()
      ..addAll(next);

    test('a plain setting chosen while an account change waits reaches the new account', () async {
      final c = await build();
      final key = c.cloudKeyFor(subtitle)!;
      final seekKey = c.cloudKeyFor('seek_time_small')!;
      await choose(c, subtitle, 35);
      await choose(c, 'seek_time_small', 15);
      switchStore({key: record('int', 30, 1000, 'other'), seekKey: record('int', 5, 1000, 'other')});
      transport.gate = Completer<void>();
      final handling = c.handleRemoteChange(changed);

      await choose(c, subtitle, 47);
      expect(valueIn(transport.store, key), 30, reason: 'held until the account is known');
      transport.gate!.complete();
      await handling;

      expect(settings.prefs.getInt(subtitle), 47);
      expect(valueIn(transport.store, key), 47);
      expect(settings.prefs.getInt('seek_time_small'), 5, reason: 'chosen before the change: the store wins');
      expect(valueIn(transport.store, seekKey), 5);
    });

    test('a removal made while an account change waits reaches the new account', () async {
      final c = await build();
      final key = c.cloudKeyFor(subtitle)!;
      await choose(c, subtitle, 35);
      switchStore({key: record('int', 30, 1000, 'other')});
      transport.gate = Completer<void>();
      final handling = c.handleRemoteChange(changed);

      await settings.prefs.remove(subtitle);
      await c.apply(const PreferenceMutation.remove(subtitle));
      transport.gate!.complete();
      await handling;

      expect(settings.prefs.getInt(subtitle), isNull);
      expect((json.decode(transport.store[key]!) as Map)['x'], isTrue);
    });

    test('a map entry chosen while an account change waits wins, an older one of the same map does not', () async {
      final c = await build();
      final key = c.cloudKeyFor(languages)!;
      await choose(
        c,
        languages,
        json.encode({
          s1: {'audio': 'nl', 'u': 5000},
          s2: {'audio': 'nl', 'u': 5000},
        }),
      );
      final accountB = json.encode({
        s1: {'audio': 'en', 'u': 1000},
        s2: {'audio': 'en', 'u': 1000},
      });
      switchStore({key: record('string', accountB, 1000, 'other')});
      transport.gate = Completer<void>();
      final handling = c.handleRemoteChange(changed);

      final now = DateTime.now().millisecondsSinceEpoch;
      await choose(
        c,
        languages,
        json.encode({
          s1: {'audio': 'nl', 'u': 5000},
          s2: {'audio': 'de', 'u': now},
        }),
      );
      transport.gate!.complete();
      await handling;

      final expected = {
        s1: {'audio': 'en', 'u': 1000},
        s2: {'audio': 'de', 'u': now},
      };
      expect(json.decode(valueIn(transport.store, key)! as String), expected);
      expect(json.decode(settings.prefs.getString(languages)!), expected);
    });

    test('a track choice since the change wins from another account, a cached server read does not', () {
      final adopt = TrackPreferenceStore.mergeFamily().adoptStore!;
      const show = '$s1|show';
      Object? result(Map<String, Object> mine) {
        final theirs = json.encode({
          show: {'a': 'en', 'u': 1000},
        });
        final merged = json.decode(adopt(json.encode({show: mine}), theirs, 2000)! as String) as Map;
        return (merged[show] as Map)['u'];
      }

      expect(result({'a': 'nl', 'u': 3000}), 3000);
      expect(result({'a': 'nl', 'u': 3000, 'sr': true}), 1000);
      expect(result({'a': 'nl', 'u': 1500}), 1000, reason: 'chosen before the change');
    });

    test('a hidden library chosen while an account change waits stays hidden', () async {
      final c = await build();
      final local = 'user_${c.activeUserScope}_hidden_libraries';
      final key = c.cloudKeyFor(local)!;
      switchStore({
        key: record('string', json.encode(['plex:9']), 1000, 'other'),
      });
      transport.gate = Completer<void>();
      final handling = c.handleRemoteChange(changed);

      await choose(c, local, json.encode(['plex:1']));
      transport.gate!.complete();
      await handling;

      expect(json.decode(settings.prefs.getString(local)!), ['plex:1']);
      expect(json.decode(valueIn(transport.store, key)! as String), ['plex:1']);
    });

    test('an account turn that times out resumes by itself once iCloud answers', () async {
      final c = await build();
      c.turnTimeout = const Duration(milliseconds: 50);
      final key = c.cloudKeyFor(subtitle)!;
      switchStore({key: record('int', 30, 1000, 'other')});
      final handling = c.handleRemoteChange(changed); // the first answer is quick
      transport.gate = Completer<void>(); // the one inside the turn is not
      await handling;
      expect(c.status.value.state, PreferenceSyncState.error, reason: 'nothing is sent, so not reported as fine');
      expect(c.status.value.errorCategory, 'timeout');
      await choose(c, subtitle, 47);
      expect(valueIn(transport.store, key), 30);

      transport.gate!.complete();
      transport.gate = null;
      await pumpEventQueue();

      expect(settings.prefs.getInt(subtitle), 47);
      expect(valueIn(transport.store, key), 47);
      expect(c.status.value.state, PreferenceSyncState.success);

      await choose(c, subtitle, 50);
      expect(valueIn(transport.store, key), 50, reason: 'sends flow again without another trigger');
    });

    test('a failed read keeps the account change open instead of pushing over the new store', () async {
      final c = await build();
      final key = c.cloudKeyFor(languages)!;
      await choose(
        c,
        languages,
        json.encode({
          s1: {'audio': 'nl', 'u': 5000},
        }),
      );
      final accountB = json.encode({
        s1: {'audio': 'en', 'u': 1000},
      });
      switchStore({key: record('string', accountB, 1000, 'other')});
      transport.failReadAll = true;
      await c.handleRemoteChange(changed);
      expect(c.status.value.errorCategory, 'readFailed');

      transport.failReadAll = false;
      await c.requestReconcile(ReconcileTrigger.imported);

      expect(valueIn(transport.store, key), accountB);
      expect(settings.prefs.getString(languages), accountB);
      expect(c.status.value.state, PreferenceSyncState.success);
    });

    test('a merged send already queued when the account changes does not reach the new account', () async {
      for (final backToA in [false, true]) {
        final c = await build();
        final key = c.cloudKeyFor(languages)!;
        final old = json.encode({
          s1: {'audio': 'nl', 'u': 5000},
        });
        await choose(c, languages, old);
        transport.gate = Completer<void>();
        final foreground = c.requestReconcile(ReconcileTrigger.foreground);
        await pumpEventQueue();
        final sending = choose(
          c,
          languages,
          json.encode({
            s1: {'audio': 'nl', 'u': 5000},
            s2: {'audio': 'de', 'u': 6000},
          }),
        );
        await pumpEventQueue();

        final account = record(
          'string',
          json.encode({
            s1: {'audio': 'en', 'u': 1000},
          }),
          1000,
          'other',
        );
        switchStore({key: account});
        final first = c.handleRemoteChange(changed);
        // Another change while the first is open, back to an account whose
        // store has moved on since. The count tells them apart, a flag cannot.
        final second = backToA ? c.handleRemoteChange(changed) : Future<void>.value();
        transport.gate!.complete();
        await Future.wait([foreground, sending, first, second]);
        await pumpEventQueue();

        final stored = json.decode(valueIn(transport.store, key)! as String) as Map;
        expect(stored[s1], {'audio': 'en', 'u': 1000});
        expect(stored[s2], {'audio': 'de', 'u': 6000}, reason: 'the store lacked it, so the local value goes there');
        expect((json.decode(settings.prefs.getString(languages)!) as Map)[s1], {'audio': 'en', 'u': 1000});
      }
    });

    test('an account change while a merged send or a reconcile reads the store stops its write', () async {
      for (final merged in [true, false]) {
        final c = await build();
        final key = c.cloudKeyFor(languages)!;
        final old = json.encode({
          s1: {'audio': 'nl', 'u': 5000},
        });
        await settings.prefs.setString(languages, old);
        transport.readGate = Completer<void>();
        final work = merged
            ? c.apply(PreferenceMutation.set(languages, old))
            : c.requestReconcile(ReconcileTrigger.foreground);
        await pumpEventQueue();

        final accountB = json.encode({
          s1: {'audio': 'en', 'u': 1000},
        });
        switchStore({key: record('string', accountB, 1000, 'other')});
        final handling = c.handleRemoteChange(changed);
        transport.readGate!.complete();
        transport.readGate = null;
        await Future.wait([work, handling]);

        expect(valueIn(transport.store, key), accountB, reason: 'merged send: $merged');
        expect(settings.prefs.getString(languages), accountB);
      }
    });

    test('a second announcement of the same switch keeps the choice made after the first', () async {
      final c = await build();
      final key = c.cloudKeyFor(subtitle)!;
      switchStore({key: record('int', 30, 1000, 'other')});
      transport.gate = Completer<void>();
      final first = c.handleRemoteChange(changed);
      await choose(c, subtitle, 47);

      switchStore({key: record('int', 60, 1000, 'other')});
      final second = c.handleRemoteChange(changed);
      transport.gate!.complete();
      await Future.wait([first, second]);

      expect(settings.prefs.getInt(subtitle), 47);
      expect(valueIn(transport.store, key), 47);
      await choose(c, subtitle, 62);
      expect(valueIn(transport.store, key), 62, reason: 'handled, so sends flow again');
    });

    test('a choice made after the change was handled survives the reconcile that follows', () async {
      final c = await build();
      final key = c.cloudKeyFor(subtitle)!;
      switchStore({key: record('int', 30, 1000, 'other')});
      transport.gate = Completer<void>();
      final handling = c.handleRemoteChange(changed);
      final question = transport.gate!;
      transport.gate = null;
      // A foreground turn handles the change before the event's own question is
      // answered. The late request must not open the change a second time.
      await c.requestReconcile(ReconcileTrigger.foreground);
      expect(settings.prefs.getInt(subtitle), 30);
      await choose(c, subtitle, 47);
      switchStore({key: record('int', 30, 1000, 'other')}); // the write was lost
      question.complete();
      await handling;
      await c.requestReconcile(ReconcileTrigger.foreground);

      expect(settings.prefs.getInt(subtitle), 47);
      expect(valueIn(transport.store, key), 47);
    });

    test('switching sync on sends nothing and reports nothing until iCloud answers', () async {
      settings = await SettingsService.getInstance();
      ICloudSyncService.debugReset();
      for (final signedIn in [false, true]) {
        transport = _LateTransport()
          ..available = signedIn
          ..gate = Completer<void>();
        final service = ICloudSyncService.debugCreate(settings: settings, transport: transport);
        final key = service.coordinator.cloudKeyFor(subtitle)!;
        final enabling = service.enable();
        await pumpEventQueue();
        await settings.write(SettingsService.subtitleFontSize, signedIn ? 47 : 46);
        await pumpEventQueue();
        expect(transport.writes, isEmpty);
        expect(service.status.value.availability, PreferenceSyncAvailability.unknown);
        expect(service.status.value.lastSuccess, isNull);

        transport.gate!.complete();
        await enabling;
        expect(
          service.status.value.availability,
          signedIn ? PreferenceSyncAvailability.ready : PreferenceSyncAvailability.unavailable,
        );
        if (signedIn) expect(valueIn(transport.store, key), 47);
        if (!signedIn) expect(transport.writes, isEmpty);
        await service.disable();
        ICloudSyncService.debugReset();
      }
    });
  });
}

/// Answers availability only once the test opens the gate. The answer itself is
/// fixed when asked, like the token lookup, and so is a store snapshot.
class _LateTransport extends FakeTransport {
  Completer<void>? gate;
  Completer<void>? readGate;

  @override
  Future<bool> isAvailable() async {
    final answer = available;
    await gate?.future;
    return answer;
  }

  @override
  Future<Map<String, String>?> readAll() async {
    final snapshot = await super.readAll();
    await readGate?.future;
    return snapshot;
  }
}
