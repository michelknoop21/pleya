import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' show ApplyInterceptor, BatchedStatements, QueryExecutor, QueryInterceptor, Value;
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

/// Generous by default so a loaded test machine never times out a healthy
/// call; the stall tests switch to [_shortTimeout] via [useShortTimeout].
var _timeout = const Duration(seconds: 2);
const _shortTimeout = Duration(milliseconds: 300);

/// The device-only keychain as the native plugin behaves: one serial queue,
/// calls handled in arrival order. Survives a "process" (each process gets
/// its own channel; a killed process's later calls are dropped).
class _FakeKeychain {
  String? value;
  final history = <String>[];
  int nonDeviceCalls = 0;
  bool failRead = false;
  bool failWrite = false;
  bool writeReturnsFalse = false;
  bool failDelete = false;

  /// While set, every call waits for it (a stalled securityd).
  Completer<void>? stall;
  void Function()? onChange;
  Future<void> _tail = Future.value();
  int _process = 0;
  MethodChannel? _live;

  MethodChannel newProcess() {
    final old = _live;
    if (old != null) {
      // A killed process sends nothing more.
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        old,
        (_) => Completer<Object?>().future,
      );
    }
    final channel = MethodChannel('test/tvos_login_backup_keychain/${_process++}');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) {
      final args = Map<String, Object?>.from(call.arguments as Map);
      // The copy must never use the iCloud keychain (checked in tearDown;
      // expect() is not allowed outside the test zone).
      if (args['scope'] != 'device') nonDeviceCalls++;
      final done = Completer<Object?>();
      _tail = _tail.then((_) async {
        if (stall != null) await stall!.future;
        try {
          done.complete(await _handle(call.method, args));
        } catch (e) {
          done.completeError(e);
        }
      });
      return done.future;
    });
    _live = channel;
    return channel;
  }

  Future<Object?> _handle(String method, Map<String, Object?> args) async {
    switch (method) {
      case 'read':
        if (failRead) throw PlatformException(code: 'KEYCHAIN', message: 'OSStatus -25308');
        return value;
      case 'write':
        if (failWrite) throw PlatformException(code: 'KEYCHAIN', message: 'OSStatus -25299');
        if (writeReturnsFalse) return false;
        value = args['value'] as String?;
        history.add('write');
        onChange?.call();
        return true;
      case 'delete':
        if (failDelete) throw PlatformException(code: 'KEYCHAIN', message: 'OSStatus -25300');
        value = null;
        history.add('delete');
        onChange?.call();
        return null;
    }
    return null;
  }
}

/// The prefs marker, owned by the test so it survives restarts and can fail.
class _FakeMarker implements LoginCopyMarker {
  bool value = false;
  bool fail = false;
  bool hang = false;
  void Function()? onChange;

  Future<void> _maybeFail() async {
    if (hang) await Completer<void>().future;
    if (fail) throw StateError('prefs unavailable');
  }

  @override
  Future<bool> isSet() async {
    await _maybeFail();
    return value;
  }

  @override
  Future<void> set() async {
    await _maybeFail();
    value = true;
    onChange?.call();
  }

  @override
  Future<void> clear() async {
    await _maybeFail();
    value = false;
    onChange?.call();
  }
}

/// One app process on the Apple TV.
class _Process {
  _Process(_FakeKeychain keychain, _FakeMarker marker, {bool restoreOnOpen = true}) {
    backup = TvosLoginBackup(
      PleyaKeychain.deviceOnly(keychain.newProcess()),
      timeout: _timeout,
      marker: _ProcessMarker(marker, this),
    );
    // The probe sits between the gate and SQLite: it sees each statement
    // right before it runs, gated or not.
    db = AppDatabase.forTesting(
      NativeDatabase.memory().interceptWith(_Probe(this)).interceptWith(backup.writeGate),
      onBeforeOpen: restoreOnOpen ? backup.restoreIfNeeded : null,
    );
    backup.attach(db);
  }

  late final TvosLoginBackup backup;
  late final AppDatabase db;
  bool killed = false;

  /// Called right before every statement that writes a sign-in table.
  void Function()? onSignInStatement;

  ConnectionRegistry get connections => ConnectionRegistry(db);
  ProfileRegistry get profiles => ProfileRegistry(db);
  ProfileConnectionRegistry get bindings => ProfileConnectionRegistry(db);

  Future<void> settle() async {
    for (var i = 0; i < 4; i++) {
      await pumpEventQueue();
      await backup.debugIdle();
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  /// The process dies now: nothing it still has in flight reaches the
  /// keychain or the marker.
  Future<void> kill() async {
    killed = true;
    await backup.dispose();
    try {
      await db.close();
    } catch (_) {}
  }
}

/// Reports each write to the three sign-in tables just before SQLite runs it.
class _Probe extends QueryInterceptor {
  _Probe(this._process);
  final _Process _process;

  static final _signIn = RegExp(
    r'^\s*(INSERT|REPLACE|UPDATE|DELETE)\b[^;]*?["`\[]?\b(connections|profiles|profile_connections)\b',
    caseSensitive: false,
  );

  void _see(String sql) {
    if (_signIn.hasMatch(sql)) _process.onSignInStatement?.call();
  }

  @override
  Future<int> runInsert(QueryExecutor executor, String statement, List<Object?> args) {
    _see(statement);
    return super.runInsert(executor, statement, args);
  }

  @override
  Future<int> runUpdate(QueryExecutor executor, String statement, List<Object?> args) {
    _see(statement);
    return super.runUpdate(executor, statement, args);
  }

  @override
  Future<int> runDelete(QueryExecutor executor, String statement, List<Object?> args) {
    _see(statement);
    return super.runDelete(executor, statement, args);
  }

  @override
  Future<void> runCustom(QueryExecutor executor, String statement, List<Object?> args) {
    _see(statement);
    return super.runCustom(executor, statement, args);
  }

  @override
  Future<void> runBatched(QueryExecutor executor, BatchedStatements statements) {
    statements.statements.forEach(_see);
    return super.runBatched(executor, statements);
  }
}

/// Drops the marker writes of a killed process.
class _ProcessMarker implements LoginCopyMarker {
  _ProcessMarker(this._inner, this._process);
  final _FakeMarker _inner;
  final _Process _process;

  @override
  Future<bool> isSet() => _inner.isSet();
  @override
  Future<void> set() => _process.killed ? Completer<void>().future : _inner.set();
  @override
  Future<void> clear() => _process.killed ? Completer<void>().future : _inner.clear();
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

const _binding = '"profileId":"local-1","connectionId":"jf-a"';

void main() {
  late _FakeKeychain keychain;
  late _FakeMarker marker;
  late _Process app;

  /// Would a restore right now bring back a copy that contains [needle]?
  bool usableCopyHolds(String needle) => !marker.value && (keychain.value?.contains(needle) ?? false);

  Future<void> seedSignIn(_Process p) async {
    await p.connections.upsert(_jellyfin('jf-a'));
    await p.connections.upsert(_pleyaServer());
    await p.profiles.upsert(
      Profile.local(id: 'local-1', displayName: 'Michel', pinHash: 'pinhash-old', createdAt: DateTime(2026)),
    );
    await p.db
        .into(p.db.profiles)
        .insert(
          ProfilesCompanion.insert(
            id: 'plex-home-x',
            kind: 'plex_home',
            displayName: 'Legacy',
            configJson: '{}',
            createdAt: 1,
          ),
        );
    await p.bindings.upsert(
      const ProfileConnection(
        profileId: 'local-1',
        connectionId: 'jf-a',
        userToken: 'secret-token-jf-a',
        userIdentifier: 'user-jf-a',
      ),
    );
  }

  /// Kill the app now and start it again after tvOS emptied Caches.
  Future<_Process> killPurgeAndRestart({bool restoreOnOpen = true}) async {
    await app.kill();
    CredentialVault.debugResetForTesting();
    app = _Process(keychain, marker, restoreOnOpen: restoreOnOpen);
    return app;
  }

  Future<void> startSignedIn() async {
    app.backup.startMirroring();
    await seedSignIn(app);
    await app.settle();
    expect(usableCopyHolds('"jf-a"'), isTrue);
  }

  /// Restart the (still empty) app with a short keychain time limit.
  Future<void> useShortTimeout() async {
    await app.kill();
    _timeout = _shortTimeout;
    app = _Process(keychain, marker);
  }

  setUp(() {
    _timeout = const Duration(seconds: 2);
    resetSharedPreferencesForTest();
    CredentialVault.debugResetForTesting();
    keychain = _FakeKeychain();
    marker = _FakeMarker();
    app = _Process(keychain, marker);
  });

  tearDown(() async {
    expect(keychain.nonDeviceCalls, 0, reason: 'the copy must never use the iCloud keychain');
    keychain.stall?.complete();
    await app.settle();
    await app.kill();
  });

  group('restore', () {
    test('a Caches purge restores rows with readable tokens, before the first query sees the table', () async {
      await startSignedIn();
      expect(marker.value, isFalse, reason: 'a confirmed write of the current state clears the marker');

      await killPurgeAndRestart();
      // The very first read already sees the restored rows: no empty
      // intermediate state for the profile providers (M4).
      final connections = await app.connections.list();
      expect(app.backup.lastRestore, LoginCopyRestore.restored);
      expect(connections.map((c) => c.id), containsAll(['jf-a', 'pleyaServer.srv-1.michel']));
      expect(connections.whereType<JellyfinConnection>().single.accessToken, 'secret-token-jf-a');
      final ps = connections.whereType<PleyaServerConnection>().single;
      expect(ps.refreshToken, 'secret-refresh-1');
      expect(ps.refreshAttemptId, 'attempt-secret-0123456789ab');
      expect((await app.profiles.get('local-1') as LocalProfile).pinHash, 'pinhash-old');
      expect((await app.bindings.listForProfile('local-1')).single.userToken, 'secret-token-jf-a');
    });

    test('the copy holds ciphertext only and nothing secret reaches the log', () async {
      MemoryLogOutput.clearLogs();
      await startSignedIn();
      final stored = keychain.value!;
      for (final secret in ['secret-token-jf-a', 'secret-refresh-1', 'attempt-secret-0123456789ab']) {
        expect(stored, isNot(contains(secret)));
      }
      final prefs = await BaseSharedPreferencesService.sharedCache();
      expect(stored, isNot(contains(prefs.getString('credential_vault_key_v1')!)));

      await killPurgeAndRestart();
      await app.connections.list();
      final logs = MemoryLogOutput.getLogs().map((e) => '${e.message} ${e.error ?? ''}').join('\n');
      expect(logs, contains('TvosLoginBackup: restored'));
      for (final secret in ['secret', 'pinhash', 'enc:v1:']) {
        expect(logs, isNot(contains(secret)));
      }
    });

    test('a row with a readable pre-vault token is encrypted for the copy (M3)', () async {
      app.backup.startMirroring();
      await app.db
          .into(app.db.connections)
          .insert(
            ConnectionsCompanion.insert(
              id: 'legacy',
              kind: 'jellyfin',
              displayName: 'Legacy',
              configJson: jsonEncode({..._jellyfin('legacy').toConfigJson(), 'accessToken': 'plain-legacy-token'}),
              createdAt: 1,
            ),
          );
      await app.db
          .into(app.db.profileConnections)
          .insert(
            ProfileConnectionsCompanion.insert(
              profileId: 'p',
              connectionId: 'legacy',
              userIdentifier: 'u',
              userToken: const Value('plain-binding-token'),
            ),
          );
      await app.settle();
      expect(keychain.value, isNotNull);
      expect(keychain.value, isNot(contains('plain-legacy-token')));
      expect(keychain.value, isNot(contains('plain-binding-token')));

      await killPurgeAndRestart();
      final restored = (await app.connections.list()).single as JellyfinConnection;
      expect(restored.accessToken, 'plain-legacy-token');
    });

    test('a reinstall (prefs and vault key gone, keychain kept) deletes the copy and restores nothing', () async {
      await startSignedIn();
      await app.kill();
      resetSharedPreferencesForTest();
      CredentialVault.debugResetForTesting();
      app = _Process(keychain, marker);
      expect(await app.connections.list(), isEmpty);
      expect(app.backup.lastRestore, LoginCopyRestore.keyChanged);
      expect(keychain.value, isNull);
    });

    test('a corrupt copy is deleted without throwing', () async {
      keychain.value = '{"v":1,"db":';
      expect(await app.connections.list(), isEmpty);
      expect(app.backup.lastRestore, LoginCopyRestore.unusable);
      expect(keychain.value, isNull);
    });

    test('a copy from another database schema is deleted without restoring', () async {
      await startSignedIn();
      final json = jsonDecode(keychain.value!) as Map<String, dynamic>;
      json['db'] = (json['db'] as int) - 1;
      keychain.value = jsonEncode(json);
      await killPurgeAndRestart();
      expect(await app.connections.list(), isEmpty);
      expect(app.backup.lastRestore, LoginCopyRestore.unusable);
      expect(keychain.value, isNull);
    });

    test('a database that still has rows is never overwritten by the copy', () async {
      await startSignedIn();
      final second = TvosLoginBackup(PleyaKeychain.deviceOnly(keychain.newProcess()), timeout: _timeout)
        ..attach(app.db);
      await second.restoreIfNeeded();
      expect(second.lastRestore, LoginCopyRestore.notNeeded);
    });

    test(
      'a stalled keychain read at start goes to sign-in, keeps the copy, and a late answer restores nothing',
      () async {
        await useShortTimeout();
        await startSignedIn();
        await app.kill();
        CredentialVault.debugResetForTesting();
        keychain.stall = Completer<void>();
        app = _Process(keychain, marker);
        app.backup.startMirroring();

        final watch = Stopwatch()..start();
        expect(await app.connections.list(), isEmpty);
        expect(watch.elapsed, lessThan(_timeout * 5));
        expect(app.backup.lastRestore, LoginCopyRestore.readFailed);

        keychain.stall!.complete();
        keychain.stall = null;
        await app.settle();
        expect(await app.connections.list(), isEmpty, reason: 'the late answer restores nothing');
        expect(keychain.value, contains('"jf-a"'), reason: 'a transient failure keeps the good copy (M2)');

        // Only once per process, even with an empty table and a healthy keychain.
        await app.backup.restoreIfNeeded();
        expect(app.backup.lastRestore, LoginCopyRestore.alreadyAttempted);
        expect(await app.connections.list(), isEmpty);
      },
    );

    test('a failed keychain read keeps the copy for the next start (M2)', () async {
      await startSignedIn();
      await app.kill();
      CredentialVault.debugResetForTesting();
      keychain.failRead = true;
      app = _Process(keychain, marker);
      app.backup.startMirroring();
      expect(await app.connections.list(), isEmpty);
      await app.settle();
      expect(app.backup.lastRestore, LoginCopyRestore.readFailed);
      expect(keychain.value, contains('"jf-a"'));

      keychain.failRead = false;
      await killPurgeAndRestart();
      expect((await app.connections.list()).map((c) => c.id), contains('jf-a'));
    });

    test('an unreadable marker keeps the copy and restores nothing', () async {
      await startSignedIn();
      await app.kill();
      CredentialVault.debugResetForTesting();
      marker.fail = true;
      app = _Process(keychain, marker);
      expect(await app.connections.list(), isEmpty);
      expect(app.backup.lastRestore, LoginCopyRestore.readFailed);
      expect(keychain.value, contains('"jf-a"'));
      marker.fail = false;
    });

    test('a marked copy is never used and is deleted', () async {
      await startSignedIn();
      marker.value = true;
      await killPurgeAndRestart();
      expect(await app.connections.list(), isEmpty);
      expect(app.backup.lastRestore, LoginCopyRestore.blocked);
      await app.settle();
      expect(keychain.value, isNull);
      expect(marker.value, isFalse, reason: 'a confirmed delete leaves nothing to guard');
    });
  });

  group('every delete leaves no usable copy of what it removes, from its first statement on', () {
    final cases = <String, (Future<void> Function(_Process p), String needle)>{
      'ConnectionRegistry.remove': ((p) => p.connections.remove('jf-a'), '"id":"jf-a"'),
      'ConnectionRegistry.clear (sign-out)': ((p) => p.connections.clear(), '"id":"jf-a"'),
      'ProfileRegistry.remove': ((p) => p.profiles.remove('local-1'), '"id":"local-1"'),
      'ProfileRegistry.dropAllPlexHomeRows': ((p) => p.profiles.dropAllPlexHomeRows(), '"id":"plex-home-x"'),
      'ProfileRegistry.clear': ((p) => p.profiles.clear(), '"id":"local-1"'),
      'ProfileConnectionRegistry.remove': ((p) => p.bindings.remove('local-1', 'jf-a'), _binding),
      'ProfileConnectionRegistry.removeAllForConnection': ((p) => p.bindings.removeAllForConnection('jf-a'), _binding),
      'ProfileConnectionRegistry.removeAllForProfile': ((p) => p.bindings.removeAllForProfile('local-1'), _binding),
      'ProfileConnectionRegistry.clear': ((p) => p.bindings.clear(), _binding),
    };
    for (final MapEntry(key: name, value: (op, needle)) in cases.entries) {
      test(name, () async {
        await startSignedIn();
        expect(usableCopyHolds(needle), isTrue);
        final atStatement = <bool>[];
        app.onSignInStatement = () => atStatement.add(usableCopyHolds(needle));

        await op(app);
        expect(atStatement, isNotEmpty);
        expect(atStatement, everyElement(isFalse), reason: 'usable copy while the statement ran');
        expect(usableCopyHolds(needle), isFalse, reason: 'usable copy right after the removal returned');

        // Killed right now and Caches purged: the removed item stays gone.
        await killPurgeAndRestart();
        expect(
          keychain.value?.contains(needle) == true && app.backup.lastRestore == LoginCopyRestore.restored,
          isFalse,
        );
      });
    }
  });

  group('tightenings never come back stale (I4)', () {
    test('setting a new PIN', () async {
      await startSignedIn();
      final profile = await app.profiles.get('local-1') as LocalProfile;
      final atStatement = <bool>[];
      app.onSignInStatement = () => atStatement.add(usableCopyHolds('pinhash-old'));
      await app.profiles.upsert(profile.copyWith(pinHash: 'pinhash-new'));
      expect(atStatement, everyElement(isFalse));

      await killPurgeAndRestart();
      final restored = await app.profiles.get('local-1');
      expect(restored is LocalProfile && restored.pinHash == 'pinhash-old', isFalse);
    });

    test('marking a binding borrowed', () async {
      await startSignedIn();
      await app.bindings.markBorrowed('local-1', 'jf-a');
      await killPurgeAndRestart();
      final rows = await app.bindings.listForProfile('local-1');
      expect(rows.any((r) => !r.borrowed), isFalse);
    });

    test('re-binding a connection as borrowed', () async {
      await startSignedIn();
      await app.bindings.upsert(
        const ProfileConnection(profileId: 'local-1', connectionId: 'jf-a', userIdentifier: 'u', borrowed: true),
      );
      await killPurgeAndRestart();
      final rows = await app.bindings.listForProfile('local-1');
      expect(rows.any((r) => !r.borrowed), isFalse);
    });

    test('a raw statement outside the registries is gated too', () async {
      await startSignedIn();
      await app.db.customStatement("UPDATE profiles SET config_json = '{}' WHERE id = 'local-1'");
      expect(usableCopyHolds('pinhash-old'), isFalse);
    });
  });

  group('ordering with a stalled keychain (I2)', () {
    test('sign-out finishes while the keychain hangs, and the copy stays unusable', () async {
      await useShortTimeout();
      await startSignedIn();
      keychain.stall = Completer<void>();
      final watch = Stopwatch()..start();
      await app.bindings.clear();
      await app.connections.clear();
      await app.profiles.clear();
      expect(watch.elapsed, lessThan(_timeout * 3), reason: 'sign-out does not wait for the keychain');
      expect(await app.connections.list(), isEmpty);
      expect(usableCopyHolds('"jf-a"'), isFalse);

      await killPurgeAndRestart();
      keychain.stall!.complete();
      keychain.stall = null;
      expect(await app.connections.list(), isEmpty);
      expect(app.backup.lastRestore, LoginCopyRestore.blocked);
    });

    test('a hung mirror write that lands after the removal never leaves a usable copy of it', () async {
      await useShortTimeout();
      await startSignedIn();
      var sawUsable = false;
      var removalStarted = false;
      void check() {
        if (removalStarted && usableCopyHolds('"id":"jf-a"')) sawUsable = true;
      }

      keychain.onChange = check;
      marker.onChange = check;
      keychain.stall = Completer<void>();
      await app.connections.upsert(_jellyfin('jf-b')); // a mirror write is now stuck in the queue
      await pumpEventQueue();
      removalStarted = true;
      await app.connections.remove('jf-a');
      await Future<void>.delayed(_timeout * 3); // the stuck write timed out on the Dart side
      keychain.stall!.complete(); // ... and lands now, after the removal
      keychain.stall = null;
      await app.settle();

      expect(sawUsable, isFalse);
      expect(keychain.value, isNot(contains('"id":"jf-a"')));
      expect(marker.value, isFalse, reason: 'cleared once the current state was confirmed');
    });

    test('a stalled write released right after a removal does not clear the marker', () async {
      await useShortTimeout();
      await startSignedIn();
      var sawUsable = false;
      var removalStarted = false;
      void check() {
        if (removalStarted && usableCopyHolds('"id":"jf-a"')) sawUsable = true;
      }

      keychain.onChange = check;
      marker.onChange = check;
      keychain.stall = Completer<void>();
      await app.connections.upsert(_jellyfin('jf-b')); // its mirror write waits in the queue
      await pumpEventQueue();
      removalStarted = true;
      await app.connections.remove('jf-a');
      keychain.stall!.complete(); // the old write lands and is confirmed before anything newer
      keychain.stall = null;
      await app.settle();

      expect(sawUsable, isFalse);
      expect(keychain.value, isNot(contains('"id":"jf-a"')));
    });

    test('a snapshot read before a write is never usable after that write', () async {
      await seedSignIn(app);
      var sawUsable = false;
      var removalStarted = false;
      void check() {
        if (removalStarted && usableCopyHolds('"id":"jf-a"')) sawUsable = true;
      }

      keychain.onChange = check;
      marker.onChange = check;
      app.backup.startMirroring(); // starts reading the tables at once
      removalStarted = true;
      await app.connections.remove('jf-a');
      await app.settle();
      expect(sawUsable, isFalse);
      expect(keychain.value, isNot(contains('"id":"jf-a"')));
    });
  });

  group('failures', () {
    test('marker and keychain both failing: the removal goes on and the copy is invalidated on retry (M1)', () async {
      await useShortTimeout();
      await startSignedIn();
      marker.fail = true;
      keychain.failDelete = true;
      keychain.failWrite = true;
      await app.connections.remove('jf-a');
      expect(await app.connections.get('jf-a'), isNull);
      await app.settle(); // the mirror after the removal failed as well
      expect(usableCopyHolds('"id":"jf-a"'), isTrue, reason: 'nothing could be written yet');

      keychain.failDelete = false; // the keychain recovers within the retries
      await Future<void>.delayed(_timeout * 4);
      expect(usableCopyHolds('"id":"jf-a"'), isFalse);
      marker.fail = false;
      keychain.failWrite = false;
    });

    test('a failed mirror write deletes the copy', () async {
      await startSignedIn();
      keychain.failWrite = true;
      await app.connections.upsert(_jellyfin('jf-b'));
      await app.settle();
      expect(keychain.value, isNull);
    });

    test('a write the keychain refuses (false) counts as failed', () async {
      await startSignedIn();
      keychain.writeReturnsFalse = true;
      await app.connections.upsert(_jellyfin('jf-b'));
      await app.settle();
      expect(keychain.value, isNull);
    });

    test('a copy over the size limit is deleted instead of written', () async {
      await startSignedIn();
      await app.profiles.upsert(
        Profile.local(id: 'big', displayName: 'x' * (TvosLoginBackup.maxBytes + 1), createdAt: DateTime(2026)),
      );
      await app.settle();
      expect(keychain.value, isNull);
    });

    test('signing out deletes the copy once the table is empty', () async {
      await startSignedIn();
      await app.bindings.clear();
      await app.connections.clear();
      await app.profiles.clear();
      await app.settle();
      expect(keychain.value, isNull);
      expect(marker.value, isFalse);
    });
  });

  test('the gate recognises writes to the three tables only', () {
    const gate = TvosLoginBackup.debugTouchesSignIn;
    for (final sql in [
      'INSERT INTO "connections" ("id") VALUES (?)',
      'INSERT OR REPLACE INTO "profiles" ("id") VALUES (?)',
      'UPDATE "profile_connections" SET "borrowed" = ?',
      'DELETE FROM "connections" WHERE "id" = ?',
      'delete from profile_connections',
      'REPLACE INTO profiles (id) VALUES (1)',
    ]) {
      expect(gate(sql), isTrue, reason: sql);
    }
    for (final sql in [
      'SELECT * FROM "connections"',
      'INSERT INTO "api_cache" ("key") VALUES (?)',
      'DELETE FROM "profiles_extra"',
      'UPDATE "download_queue" SET x = 1',
    ]) {
      expect(gate(sql), isFalse, reason: sql);
    }
  });
}
