import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/connection/connection.dart';
import 'package:pleya/connection/connection_registry.dart';
import 'package:pleya/connection/tvos_login_backup.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/profiles/profile.dart';
import 'package:pleya/profiles/profile_connection.dart';
import 'package:pleya/profiles/profile_connection_registry.dart';
import 'package:pleya/profiles/profile_registry.dart';
import 'package:pleya/services/base_shared_preferences_service.dart';
import 'package:pleya/services/credential_vault.dart';
import 'package:pleya/services/pleya_keychain.dart';
import 'package:pleya/utils/app_logger.dart';

import '../test_helpers/prefs.dart';

const _channel = MethodChannel('test/tvos_login_backup_keychain');

/// The device-only keychain as the native plugin behaves: calls are handled
/// one at a time in the order they arrive (a serial queue).
class _FakeKeychain {
  String? value;
  final ops = <String>[];
  final history = <String?>[];
  bool failWrite = false;
  bool failDelete = false;
  Completer<void>? holdWrites;
  Future<void> _tail = Future.value();

  void attach() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_channel, (call) {
      final args = Map<String, Object?>.from(call.arguments as Map);
      expect(args['scope'], 'device', reason: 'the backup must never use the iCloud keychain');
      final done = Completer<Object?>();
      _tail = _tail.then((_) async {
        try {
          done.complete(await _handle(call.method, args));
        } catch (e) {
          done.completeError(e);
        }
      });
      return done.future;
    });
  }

  Future<Object?> _handle(String method, Map<String, Object?> args) async {
    switch (method) {
      case 'read':
        return value;
      case 'write':
        if (holdWrites != null) await holdWrites!.future;
        if (failWrite) throw PlatformException(code: 'KEYCHAIN', message: 'OSStatus -25299');
        value = args['value'] as String?;
        ops.add('write');
        history.add(value);
        return true;
      case 'delete':
        if (failDelete) throw PlatformException(code: 'KEYCHAIN', message: 'OSStatus -25300');
        value = null;
        ops.add('delete');
        history.add(null);
        return null;
    }
    return null;
  }
}

JellyfinConnection _jellyfin(String id) => JellyfinConnection(
  id: id,
  baseUrl: 'https://jellyfin.local',
  serverName: 'Home',
  serverMachineId: 'jf-machine-$id',
  userId: 'user-$id',
  userName: 'edde',
  accessToken: 'secret-token-$id',
  deviceId: 'dev-1',
  createdAt: DateTime.fromMillisecondsSinceEpoch(1_000_000),
);

PleyaServerConnection _pleyaServer() => PleyaServerConnection(
  id: 'pleyaServer.srv-1.michel',
  baseUrl: 'https://nas.example.org',
  serverId: 'srv-1',
  serverName: 'Zolder',
  userName: 'michel',
  refreshToken: 'secret-refresh-1',
  refreshAttemptId: 'attempt-secret-0123456789ab',
  createdAt: DateTime.utc(2026, 12, 20),
);

/// Let table-update events reach the mirror and every write finish.
Future<void> settle(TvosLoginBackup b) async {
  for (var i = 0; i < 3; i++) {
    await pumpEventQueue();
    await b.debugIdle();
  }
}

void main() {
  late _FakeKeychain keychain;
  late AppDatabase db;
  late TvosLoginBackup backup;

  AppDatabase openFreshDb() => AppDatabase.forTesting(NativeDatabase.memory());

  TvosLoginBackup install(AppDatabase database) {
    final b = TvosLoginBackup(database, const PleyaKeychain.deviceOnly(_channel));
    TvosLoginBackup.install(b);
    return b;
  }

  /// A new process after tvOS emptied Caches: same prefs and keychain, empty database.
  Future<void> purgeCachesAndRestart() async {
    await settle(backup);
    TvosLoginBackup.debugUninstall();
    await db.close();
    CredentialVault.debugResetForTesting();
    db = openFreshDb();
    backup = install(db);
  }

  Future<void> seedSignIn() async {
    await ConnectionRegistry(db).upsert(_jellyfin('jf-a'));
    await ConnectionRegistry(db).upsert(_pleyaServer());
    await ProfileRegistry(
      db,
    ).upsert(Profile.local(id: 'local-1', displayName: 'Michel', pinHash: 'pinhash-secret', createdAt: DateTime(2026)));
    await ProfileConnectionRegistry(db).upsert(
      const ProfileConnection(
        profileId: 'local-1',
        connectionId: 'jf-a',
        userToken: 'secret-token-jf-a',
        userIdentifier: 'user-jf-a',
      ),
    );
  }

  setUp(() {
    resetSharedPreferencesForTest();
    CredentialVault.debugResetForTesting();
    keychain = _FakeKeychain()..attach();
    db = openFreshDb();
    backup = install(db);
  });

  tearDown(() async {
    await settle(backup);
    TvosLoginBackup.debugUninstall();
    await db.close();
  });

  test('a Caches purge restores connections, profiles and bindings with readable tokens', () async {
    backup.startMirroring();
    await seedSignIn();
    await settle(backup);
    expect(keychain.value, isNotNull);

    await purgeCachesAndRestart();
    expect(await ConnectionRegistry(db).list(), isEmpty);

    expect(await backup.restoreIfNeeded(), isTrue);
    final connections = await ConnectionRegistry(db).list();
    expect(connections.map((c) => c.id), containsAll(['jf-a', 'pleyaServer.srv-1.michel']));
    final jf = connections.whereType<JellyfinConnection>().single;
    expect(jf.accessToken, 'secret-token-jf-a');
    final ps = connections.whereType<PleyaServerConnection>().single;
    expect(ps.refreshToken, 'secret-refresh-1');
    expect(ps.refreshAttemptId, 'attempt-secret-0123456789ab');
    final profile = await ProfileRegistry(db).get('local-1') as LocalProfile;
    expect(profile.pinHash, 'pinhash-secret');
    final binding = (await ProfileConnectionRegistry(db).listForProfile('local-1')).single;
    expect(binding.userToken, 'secret-token-jf-a');
  });

  test('the keychain copy holds ciphertext, not tokens, and nothing secret reaches the log', () async {
    MemoryLogOutput.clearLogs();
    backup.startMirroring();
    await seedSignIn();
    await settle(backup);
    final stored = keychain.value!;
    for (final secret in ['secret-token-jf-a', 'secret-refresh-1', 'attempt-secret-0123456789ab']) {
      expect(stored, isNot(contains(secret)));
    }
    final prefs = await BaseSharedPreferencesService.sharedCache();
    expect(stored, isNot(contains(prefs.getString('credential_vault_key_v1')!)));

    await purgeCachesAndRestart();
    await backup.restoreIfNeeded();
    final logs = MemoryLogOutput.getLogs().map((e) => '${e.message} ${e.error ?? ''}').join('\n');
    expect(logs, contains('TvosLoginBackup: restored'));
    for (final secret in ['secret', 'pinhash', 'enc:v1:']) {
      expect(logs, isNot(contains(secret)));
    }
  });

  test('a reinstall (prefs and vault key gone, keychain kept) deletes the backup and restores nothing', () async {
    backup.startMirroring();
    await seedSignIn();
    await settle(backup);

    await purgeCachesAndRestart();
    resetSharedPreferencesForTest();
    CredentialVault.debugResetForTesting();

    expect(await backup.restoreIfNeeded(), isFalse);
    expect(await ConnectionRegistry(db).list(), isEmpty);
    expect(keychain.value, isNull);
  });

  test('a corrupt backup is deleted without throwing', () async {
    keychain.value = '{"v":1,"db":';
    expect(await backup.restoreIfNeeded(), isFalse);
    expect(keychain.value, isNull);
    expect(await ConnectionRegistry(db).list(), isEmpty);
  });

  test('a backup from another database schema is deleted without restoring', () async {
    backup.startMirroring();
    await seedSignIn();
    await settle(backup);
    final json = jsonDecode(keychain.value!) as Map<String, dynamic>;
    json['db'] = (json['db'] as int) - 1;
    keychain.value = jsonEncode(json);

    await purgeCachesAndRestart();
    keychain.value = jsonEncode(json);
    expect(await backup.restoreIfNeeded(), isFalse);
    expect(keychain.value, isNull);
    expect(await ConnectionRegistry(db).list(), isEmpty);
  });

  test('restore runs once per process: a sign-out back to setup does not restore', () async {
    expect(await backup.restoreIfNeeded(), isFalse);
    backup.startMirroring();
    await seedSignIn();
    await settle(backup);
    expect(await backup.restoreIfNeeded(), isFalse);
  });

  test('a database that still has connections is never overwritten by the backup', () async {
    backup.startMirroring();
    await seedSignIn();
    await settle(backup);
    await ConnectionRegistry(db).upsert(_jellyfin('jf-b'));
    // No mirror for jf-b yet: the restore must still leave the database alone.
    expect(await TvosLoginBackup(db, const PleyaKeychain.deviceOnly(_channel)).restoreIfNeeded(), isFalse);
  });

  test('sign-out (clear) deletes the backup; a purge afterwards leads to sign-in', () async {
    backup.startMirroring();
    await seedSignIn();
    await settle(backup);

    await ProfileConnectionRegistry(db).clear();
    await ConnectionRegistry(db).clear();
    await ProfileRegistry(db).clear();
    await settle(backup);
    expect(keychain.value, isNull);

    await purgeCachesAndRestart();
    expect(await backup.restoreIfNeeded(), isFalse);
    expect(await ConnectionRegistry(db).list(), isEmpty);
  });

  test('when removal returns, the backup no longer holds the removed connection', () async {
    backup.startMirroring();
    await seedSignIn();
    await settle(backup);
    expect(keychain.value, contains('jf-a'));

    // Kill right after the removal: no mirror write gets the chance to run.
    await ConnectionRegistry(db).remove('jf-a');
    expect(keychain.value == null || !keychain.value!.contains('"jf-a"'), isTrue);

    await settle(backup);
    expect(keychain.value, isNotNull);
    expect(keychain.value, isNot(contains('"jf-a"')));
  });

  test('a mirror write that read the tables before a removal never lands after it', () async {
    backup.startMirroring();
    await seedSignIn();
    await settle(backup);
    keychain.ops.clear();

    // A token rotation triggers a mirror; the removal starts while that
    // mirror is between reading the tables and writing the keychain.
    final rotated = _jellyfin('jf-a');
    await ConnectionRegistry(db).upsert(rotated);
    final removal = ConnectionRegistry(db).remove('jf-a');
    await removal;
    await settle(backup);

    final firstDelete = keychain.ops.indexOf('delete');
    expect(firstDelete, isNonNegative);
    expect(keychain.value, isNot(contains('"jf-a"')));
    // Every write after the removal's delete holds the state without jf-a.
    await purgeCachesAndRestart();
    await backup.restoreIfNeeded();
    expect((await ConnectionRegistry(db).list()).map((c) => c.id), isNot(contains('jf-a')));
  });

  test('a snapshot read before a removal is never written after the removal deleted the backup', () async {
    await seedSignIn();
    // The first mirror starts reading the tables at once; the removal begins
    // while that read is still running.
    backup.startMirroring();
    final removal = ConnectionRegistry(db).remove('jf-a');
    await removal;
    await settle(backup);

    final firstDelete = keychain.history.indexOf(null);
    expect(firstDelete, isNonNegative);
    for (final written in keychain.history.skip(firstDelete + 1)) {
      expect(
        written == null || !written.contains('"jf-a"'),
        isTrue,
        reason: 'a stale snapshot landed after the delete',
      );
    }
  });

  test('a removal during a write that is still in the keychain queue wins', () async {
    backup.startMirroring();
    await seedSignIn();
    await settle(backup);

    keychain.holdWrites = Completer<void>();
    await ConnectionRegistry(db).upsert(_jellyfin('jf-a')); // mirror write now held in the queue
    await pumpEventQueue();
    final removal = ConnectionRegistry(db).remove('jf-a');
    keychain.holdWrites!.complete();
    keychain.holdWrites = null;
    await removal;
    await settle(backup);

    await purgeCachesAndRestart();
    await backup.restoreIfNeeded();
    expect((await ConnectionRegistry(db).list()).map((c) => c.id), isNot(contains('jf-a')));
  });

  test('a failed delete blocks a later restore (fail-closed)', () async {
    backup.startMirroring();
    await seedSignIn();
    await settle(backup);

    keychain.failDelete = true;
    keychain.failWrite = true;
    await ConnectionRegistry(db).remove('jf-a');
    await settle(backup);
    expect(keychain.value, contains('"jf-a"'), reason: 'the stale copy is still in the keychain');

    keychain.failDelete = false;
    keychain.failWrite = false;
    await purgeCachesAndRestart();
    expect(await backup.restoreIfNeeded(), isFalse);
    expect(await ConnectionRegistry(db).list(), isEmpty);
    expect(keychain.value, isNull);
  });

  test('a failed mirror write deletes the backup instead of leaving an old one', () async {
    backup.startMirroring();
    await seedSignIn();
    await settle(backup);
    keychain.failWrite = true;
    await ConnectionRegistry(db).upsert(_jellyfin('jf-b'));
    await settle(backup);
    expect(keychain.value, isNull);
  });

  test('guardRemoval without an installed backup just runs the removal', () async {
    TvosLoginBackup.debugUninstall();
    await ConnectionRegistry(db).upsert(_jellyfin('jf-a'));
    await ConnectionRegistry(db).remove('jf-a');
    expect(await ConnectionRegistry(db).list(), isEmpty);
    expect(keychain.ops, isEmpty);
    backup = install(db);
  });
}
