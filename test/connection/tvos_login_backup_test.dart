import 'dart:async';
import 'dart:convert';
import 'dart:io';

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
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';

/// Generous by default so a loaded machine never times out a healthy call;
/// the stall tests switch to [_shortTimeout].
var _timeout = const Duration(seconds: 2);
const _shortTimeout = Duration(milliseconds: 300);

const _marker = TvosLoginBackup.blockedPrefKey;

/// The SharedPreferences platform (the real marker code runs on top of it),
/// with the marker key able to fail or hang. Survives restarts like
/// NSUserDefaults does.
base class _Prefs extends InMemorySharedPreferencesAsync {
  _Prefs() : super.empty();

  bool failMarker = false;
  bool hangMarker = false;
  bool markerStored = false;

  /// Marker sets: only the write gate sets it, and each set is one call a
  /// hung store makes it wait on.
  int markerSets = 0;
  void Function()? onChange;

  Future<void> _markerCall() async {
    if (hangMarker) await Completer<void>().future;
    if (failMarker) throw PlatformException(code: 'prefs', message: 'unavailable');
  }

  @override
  Future<bool> setBool(String key, bool value, SharedPreferencesOptions options) async {
    if (key == _marker) {
      markerSets++;
      await _markerCall();
    }
    final result = await super.setBool(key, value, options);
    if (key == _marker) {
      markerStored = value;
      onChange?.call();
    }
    return result;
  }

  @override
  Future<bool> clear(ClearPreferencesParameters parameters, SharedPreferencesOptions options) async {
    final hitsMarker = parameters.filter.allowList?.contains(_marker) ?? true;
    if (hitsMarker) await _markerCall();
    final result = await super.clear(parameters, options);
    if (hitsMarker) {
      markerStored = false;
      onChange?.call();
    }
    return result;
  }

  /// Power cut before cfprefsd wrote the marker to disk.
  Future<void> loseMarker() async {
    await super.clear(
      const ClearPreferencesParameters(filter: PreferencesFilters(allowList: {_marker})),
      const SharedPreferencesOptions(),
    );
    markerStored = false;
  }
}

/// The device-only keychain: one serial queue, calls in arrival order.
class _Keychain {
  String? value;
  int nonDeviceCalls = 0;
  bool failRead = false;
  bool failWrite = false;
  bool writeReturnsFalse = false;
  bool failDelete = false;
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
        onChange?.call();
        return true;
      case 'delete':
        if (failDelete) throw PlatformException(code: 'KEYCHAIN', message: 'OSStatus -25300');
        value = null;
        onChange?.call();
        return null;
    }
    return null;
  }
}

/// Sees each write to a sign-in table just before SQLite runs it, gated or
/// not, and can hold it there.
class _Probe extends QueryInterceptor {
  _Probe(this._process);
  final _Process _process;

  static final _signIn = RegExp(
    r'^\s*(INSERT|REPLACE|UPDATE|DELETE)\b[^;]*?\b(connections|profiles|profile_connections)\b',
    caseSensitive: false,
  );

  Future<void> _see(String sql) async {
    if (!_signIn.hasMatch(sql)) return;
    _process.onSignInStatement?.call();
    final hold = _process.holdNextStatement;
    if (hold != null) {
      _process.holdNextStatement = null;
      _process.statementHeld.complete();
      await hold.future;
    }
  }

  @override
  Future<int> runInsert(QueryExecutor executor, String statement, List<Object?> args) async {
    await _see(statement);
    return super.runInsert(executor, statement, args);
  }

  @override
  Future<int> runUpdate(QueryExecutor executor, String statement, List<Object?> args) async {
    await _see(statement);
    return super.runUpdate(executor, statement, args);
  }

  @override
  Future<int> runDelete(QueryExecutor executor, String statement, List<Object?> args) async {
    await _see(statement);
    return super.runDelete(executor, statement, args);
  }

  @override
  Future<void> runCustom(QueryExecutor executor, String statement, List<Object?> args) async {
    await _see(statement);
    return super.runCustom(executor, statement, args);
  }

  @override
  Future<List<Map<String, Object?>>> runSelect(QueryExecutor executor, String statement, List<Object?> args) async {
    await _see(statement);
    return super.runSelect(executor, statement, args);
  }

  @override
  Future<void> runBatched(QueryExecutor executor, BatchedStatements statements) async {
    for (final s in statements.statements) {
      await _see(s);
    }
    return super.runBatched(executor, statements);
  }
}

/// One app process on the Apple TV, with its database file under "Caches".
class _Process {
  _Process(this.file, _Keychain keychain, {bool gated = true}) {
    backup = TvosLoginBackup(PleyaKeychain.deviceOnly(keychain.newProcess()), timeout: _timeout);
    final probed = NativeDatabase(file).interceptWith(_Probe(this));
    db = gated
        ? AppDatabase.forTesting(probed.interceptWith(backup.writeGate), onCreated: backup.restore)
        // An older build: no gate, no restore.
        : AppDatabase.forTesting(probed);
    backup.attach(db);
  }

  final File file;
  late final TvosLoginBackup backup;
  late final AppDatabase db;
  void Function()? onSignInStatement;
  Completer<void>? holdNextStatement;
  Completer<void> statementHeld = Completer<void>();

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

  Future<void> kill() async {
    await backup.dispose();
    try {
      await db.close();
    } catch (_) {}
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

const _binding = '"profileId":"local-1","connectionId":"jf-a"';

void main() {
  late Directory dir;
  late File dbFile;
  late _Prefs prefs;
  late _Keychain keychain;
  late _Process app;

  int logCount(String needle) => MemoryLogOutput.getLogs().where((e) => e.message.toString().contains(needle)).length;

  /// Would a restore after a Caches purge bring back a copy containing [needle]?
  bool usableCopyHolds(String needle) => !prefs.markerStored && (keychain.value?.contains(needle) ?? false);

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

  /// Stop the app now; the prefs cache and vault key are re-read on start.
  Future<void> kill() async {
    await app.kill();
    CredentialVault.debugResetForTesting();
    BaseSharedPreferencesService.resetForTesting();
  }

  Future<void> purgeCaches() async {
    for (final suffix in ['', '-wal', '-shm', '-journal']) {
      final f = File('${dbFile.path}$suffix');
      if (await f.exists()) await f.delete();
    }
  }

  Future<_Process> start({bool gated = true}) async {
    app = _Process(dbFile, keychain, gated: gated);
    if (gated) app.backup.startMirroring();
    return app;
  }

  Future<void> killPurgeAndRestart() async {
    await kill();
    await purgeCaches();
    await start();
  }

  Future<void> startSignedIn() async {
    await seedSignIn(app);
    await app.settle();
    expect(usableCopyHolds('"id":"jf-a"'), isTrue);
  }

  Future<void> useShortTimeout() async {
    await kill();
    _timeout = _shortTimeout;
    await start();
  }

  setUp(() async {
    _timeout = const Duration(seconds: 2);
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    prefs = _Prefs();
    SharedPreferencesAsyncPlatform.instance = prefs;
    BaseSharedPreferencesService.resetForTesting();
    CredentialVault.debugResetForTesting();
    dir = await Directory.systemTemp.createTemp('tvos_login_backup');
    dbFile = File('${dir.path}/pleya_downloads.db');
    keychain = _Keychain();
    await start();
  });

  tearDown(() async {
    expect(keychain.nonDeviceCalls, 0, reason: 'the copy must never use the iCloud keychain');
    keychain.stall?.complete();
    keychain.stall = null;
    prefs.hangMarker = false;
    prefs.failMarker = false;
    await app.settle();
    await app.kill();
    await dir.delete(recursive: true);
  });

  group('restore', () {
    test('after a Caches purge the first query already sees the restored rows', () async {
      await startSignedIn();
      expect(prefs.markerStored, isFalse, reason: 'a confirmed write of the current state clears the marker');

      await killPurgeAndRestart();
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

    test('N1: an older build signs out; back on this build without a purge nothing returns', () async {
      await startSignedIn();
      await kill();
      await start(gated: false); // the older build knows no copy and no marker
      await app.bindings.clear();
      await app.connections.clear();
      await app.profiles.clear();
      expect(usableCopyHolds('"id":"jf-a"'), isTrue, reason: 'the older build left the copy as it was');
      await kill();

      await start();
      expect(await app.connections.list(), isEmpty);
      expect(app.backup.lastRestore, LoginCopyRestore.notRun, reason: 'the database file still existed');
    });

    test('N1: the marker is lost (power cut) after a sign-out; without a purge nothing returns', () async {
      await useShortTimeout();
      await startSignedIn();
      keychain.stall = Completer<void>(); // the keychain delete never lands
      await app.bindings.clear();
      await app.connections.clear();
      await app.profiles.clear();
      await kill();
      await prefs.loseMarker();
      keychain.stall!.complete();
      keychain.stall = null;
      expect(usableCopyHolds('"id":"jf-a"'), isTrue);

      await start();
      expect(await app.connections.list(), isEmpty);
      expect(app.backup.lastRestore, LoginCopyRestore.notRun);
    });

    test('the copy holds ciphertext only and nothing secret reaches the log', () async {
      MemoryLogOutput.clearLogs();
      await startSignedIn();
      final stored = keychain.value!;
      for (final secret in ['secret-token-jf-a', 'secret-refresh-1', 'attempt-secret-0123456789ab']) {
        expect(stored, isNot(contains(secret)));
      }
      final cache = await BaseSharedPreferencesService.sharedCache();
      expect(stored, isNot(contains(cache.getString('credential_vault_key_v1')!)));

      await killPurgeAndRestart();
      await app.connections.list();
      final logs = MemoryLogOutput.getLogs().map((e) => '${e.message} ${e.error ?? ''}').join('\n');
      expect(logs, contains('TvosLoginBackup: restored'));
      for (final secret in ['secret', 'pinhash', 'enc:v1:']) {
        expect(logs, isNot(contains(secret)));
      }
    });

    test('a row with a readable pre-vault token is encrypted for the copy (M3)', () async {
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
      expect(((await app.connections.list()).single as JellyfinConnection).accessToken, 'plain-legacy-token');
    });

    test('a reinstall (prefs and vault key gone, keychain kept) deletes the copy', () async {
      await startSignedIn();
      await kill();
      prefs = _Prefs();
      SharedPreferencesAsyncPlatform.instance = prefs;
      BaseSharedPreferencesService.resetForTesting();
      await purgeCaches();
      await start();
      expect(await app.connections.list(), isEmpty);
      expect(app.backup.lastRestore, LoginCopyRestore.keyChanged);
      await app.settle();
      expect(keychain.value, isNull);
    });

    test('P1: killed while the restore waits, the next start opens and asks to sign in', () async {
      await startSignedIn();
      await kill();
      await purgeCaches();
      keychain.stall = Completer<void>(); // securityd is slow
      await start();
      final opening = app.connections.list();
      await Future<void>.delayed(const Duration(milliseconds: 300)); // schema created, read pending
      // What a kill leaves on disk at this moment.
      final killed = File('${dir.path}/killed.db');
      for (final suffix in ['', '-wal', '-shm', '-journal']) {
        final f = File('${dbFile.path}$suffix');
        if (await f.exists()) await f.copy('${killed.path}$suffix');
      }
      keychain.stall!.complete();
      keychain.stall = null;
      await opening;
      await kill();

      app = _Process(killed, keychain);
      app.backup.startMirroring();
      expect(await app.connections.list(), isEmpty, reason: 'the database opens, without restore');
      expect(app.backup.lastRestore, LoginCopyRestore.notRun);
      await app.settle();
      expect(keychain.value, isNull, reason: 'the empty state is mirrored: no old login can come back later');
    });

    test('a corrupt copy is deleted without throwing', () async {
      await kill();
      await purgeCaches();
      keychain.value = '{"v":1,"db":';
      await start();
      expect(await app.connections.list(), isEmpty);
      expect(app.backup.lastRestore, LoginCopyRestore.unusable);
      expect(keychain.value, isNull);
    });

    test('a copy made before the update is still read', () async {
      await startSignedIn();
      final before = (await app.connections.list()).map((c) => c.id).toSet();
      final json = jsonDecode(keychain.value!) as Map<String, dynamic>;
      json['db'] = 23;
      await kill();
      keychain.value = jsonEncode(json);
      await purgeCaches();
      await start();
      expect((await app.connections.list()).map((c) => c.id).toSet(), before);
    });

    for (final (what, schema) in [('an older', 22), ('a newer', 1000)])
      test('a copy from $what database schema is deleted without restoring', () async {
        await startSignedIn();
        final json = jsonDecode(keychain.value!) as Map<String, dynamic>;
        json['db'] = schema;
        await kill();
        keychain.value = jsonEncode(json);
        await purgeCaches();
        await start();
        expect(await app.connections.list(), isEmpty);
        expect(app.backup.lastRestore, LoginCopyRestore.unusable);
        expect(keychain.value, isNull);
      });

    test('a stalled read on the purge start means signing in again; no later retry (N4)', () async {
      await useShortTimeout();
      await startSignedIn();
      await kill();
      await purgeCaches();
      keychain.stall = Completer<void>();
      await start();
      expect(await app.connections.list(), isEmpty); // opens although the read never answers
      expect(keychain.stall!.isCompleted, isFalse);
      expect(app.backup.lastRestore, LoginCopyRestore.readFailed);

      keychain.stall!.complete(); // a late answer restores nothing
      keychain.stall = null;
      await app.settle();
      expect(await app.connections.list(), isEmpty);

      await kill(); // the next start finds a database: no retry
      await start();
      expect(await app.connections.list(), isEmpty);
      expect(app.backup.lastRestore, LoginCopyRestore.notRun);
    });

    test('a failed read on the purge start means signing in again', () async {
      await startSignedIn();
      await kill();
      await purgeCaches();
      keychain.failRead = true;
      await start();
      expect(await app.connections.list(), isEmpty);
      expect(app.backup.lastRestore, LoginCopyRestore.readFailed);
      keychain.failRead = false;
    });

    test('the real prefs marker: set before the statement, cleared after confirmation, blocks after a purge', () async {
      await startSignedIn();
      final markerAtStatement = <bool>[];
      app.onSignInStatement = () => markerAtStatement.add(prefs.markerStored);
      await app.connections.upsert(_jellyfin('jf-b'));
      expect(markerAtStatement, [isTrue]);
      await app.settle();
      expect(prefs.markerStored, isFalse);

      keychain.stall = Completer<void>(); // the copy cannot catch up
      await app.connections.remove('jf-a');
      expect(prefs.markerStored, isTrue);
      await kill();
      await purgeCaches();
      keychain.stall!.complete();
      keychain.stall = null;
      await start();
      expect(await app.connections.list(), isEmpty);
      expect(app.backup.lastRestore, LoginCopyRestore.blocked);
      await app.settle();
      expect(keychain.value, isNull);
      expect(prefs.markerStored, isFalse, reason: 'a confirmed delete leaves nothing to guard');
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

        await killPurgeAndRestart();
        final back = app.backup.lastRestore == LoginCopyRestore.restored && (keychain.value?.contains(needle) ?? false);
        expect(back, isFalse);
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
      expect((await app.bindings.listForProfile('local-1')).any((r) => !r.borrowed), isFalse);
    });

    test('re-binding a connection as borrowed', () async {
      await startSignedIn();
      await app.bindings.upsert(
        const ProfileConnection(profileId: 'local-1', connectionId: 'jf-a', userIdentifier: 'u', borrowed: true),
      );
      await killPurgeAndRestart();
      expect((await app.bindings.listForProfile('local-1')).any((r) => !r.borrowed), isFalse);
    });

    test('a raw statement outside the registries is gated and mirrored afterwards', () async {
      await startSignedIn();
      final atStatement = <bool>[];
      app.onSignInStatement = () => atStatement.add(usableCopyHolds('pinhash-old'));
      // customStatement reports no table update: only the gate schedules the mirror.
      await app.db.customStatement(
        "UPDATE profiles SET config_json = '{\"pinHash\":\"pinhash-raw\"}' WHERE id = 'local-1'",
      );
      expect(atStatement, [isFalse]);
      await app.settle();
      expect(keychain.value, contains('pinhash-raw'));
      expect(prefs.markerStored, isFalse);
    });
  });

  group('statement shapes', () {
    test('a batch is gated', () async {
      await startSignedIn();
      final atStatement = <bool>[];
      app.onSignInStatement = () => atStatement.add(usableCopyHolds('"id":"local-1"'));
      await app.db.batch((b) => b.deleteWhere(app.db.profiles, (t) => t.id.equals('local-1')));
      expect(atStatement, isNotEmpty);
      expect(atStatement, everyElement(isFalse));
    });

    test('INSERT ... RETURNING is gated', () async {
      await startSignedIn();
      final atStatement = <bool>[];
      app.onSignInStatement = () => atStatement.add(prefs.markerStored);
      await app.db
          .into(app.db.profiles)
          .insertReturning(
            ProfilesCompanion.insert(id: 'ret', kind: 'local', displayName: 'R', configJson: '{}', createdAt: 1),
          );
      expect(atStatement, [isTrue]);
    });

    test('a rolled-back transaction leaves the copy at the committed state (Zone.root)', () async {
      await startSignedIn();
      await expectLater(
        app.db.transaction(() async {
          await app.connections.remove('jf-a');
          await Future<void>.delayed(const Duration(milliseconds: 50));
          throw StateError('rollback');
        }),
        throwsStateError,
      );
      await app.settle();
      expect(await app.connections.get('jf-a'), isNotNull);
      // The mirror read waited for the transaction instead of joining it.
      expect(keychain.value, contains('"id":"jf-a"'));
      expect(prefs.markerStored, isFalse);
    });

    test('a usable copy never holds a row of a transaction that rolls back (Zone.root)', () async {
      await startSignedIn();
      var sawUncommitted = false;
      void check() {
        if (usableCopyHolds('"id":"jf-new"')) sawUncommitted = true;
      }

      keychain.onChange = check;
      prefs.onChange = check;
      await expectLater(
        app.db.transaction(() async {
          await app.connections.upsert(_jellyfin('jf-new'));
          await Future<void>.delayed(const Duration(milliseconds: 100));
          throw StateError('rollback');
        }),
        throwsStateError,
      );
      await app.settle();
      expect(sawUncommitted, isFalse);
      expect(await app.connections.get('jf-new'), isNull);
    });

    test('a mirror that starts while a statement is held never clears the marker', () async {
      await seedSignIn(app); // mirroring is started by start(); settle first
      await app.settle();
      final hold = app.holdNextStatement = Completer<void>();
      app.statementHeld = Completer<void>();
      final removal = app.connections.remove('jf-a');
      await app.statementHeld.future; // marker set, DELETE not yet run
      app.db.markTablesUpdated({app.db.profiles}); // a mirror run starts now
      await pumpEventQueue();
      await app.backup.debugIdle();
      expect(usableCopyHolds('"id":"jf-a"'), isFalse);
      hold.complete();
      await removal;
      expect(usableCopyHolds('"id":"jf-a"'), isFalse);
    });

    test('a keychain answer that lands while the statement runs leaves the marker set', () async {
      await startSignedIn();
      keychain.stall = Completer<void>();
      await app.profiles.upsert(
        Profile.local(id: 'local-2', displayName: 'Tweede', createdAt: DateTime(2026)),
      ); // its mirror write waits in the keychain queue
      await pumpEventQueue();
      final hold = app.holdNextStatement = Completer<void>();
      app.statementHeld = Completer<void>();
      final removal = app.connections.remove('jf-a');
      await app.statementHeld.future;
      keychain.stall!.complete(); // the old write, with jf-a, is confirmed now
      keychain.stall = null;
      await pumpEventQueue();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(usableCopyHolds('"id":"jf-a"'), isFalse);
      hold.complete();
      await removal;
      await app.settle();
      expect(usableCopyHolds('"id":"jf-a"'), isFalse);
    });

    test('the gate treats anything but a plain read that names a table as a write (N3)', () {
      const gate = TvosLoginBackup.debugTouchesSignIn;
      for (final sql in [
        'INSERT INTO "connections" ("id") VALUES (?)',
        'UPDATE "profile_connections" SET "borrowed" = ?',
        'DELETE FROM "connections" WHERE "id" = ?',
        '/* c */ DELETE FROM profiles',
        'DELETE FROM main.profiles',
        'DELETE FROM "main"."profiles"',
        'WITH x AS (SELECT 1) DELETE FROM profile_connections',
        'DROP TABLE connections',
        'INSERT INTO "profiles" ("id") VALUES (?) RETURNING *',
      ]) {
        expect(gate(sql), isTrue, reason: sql);
      }
      for (final sql in [
        'SELECT * FROM "connections"',
        'PRAGMA table_info(profiles)',
        'INSERT INTO "api_cache" ("key") VALUES (?)',
        'DELETE FROM "profiles_extra"',
        'UPDATE "user_profiles" SET x = 1',
      ]) {
        expect(gate(sql), isFalse, reason: sql);
      }
    });
  });

  group('stalls and failures', () {
    test('sign-out finishes while the keychain hangs, and the copy stays unusable', () async {
      await useShortTimeout();
      await startSignedIn();
      keychain.stall = Completer<void>();
      final setsBefore = prefs.markerSets;
      MemoryLogOutput.clearLogs();
      await app.bindings.clear();
      await app.connections.clear();
      await app.profiles.clear();
      // Returned with the keychain still stalled; the writer waited on one
      // marker and on no keychain call.
      expect(keychain.stall!.isCompleted, isFalse);
      expect(prefs.markerSets - setsBefore, 1);
      expect(logCount('marker write failed'), 0);
      expect(logCount('could not mark or delete'), 0);
      expect(usableCopyHolds('"id":"jf-a"'), isFalse);

      await kill();
      await purgeCaches();
      keychain.stall!.complete();
      keychain.stall = null;
      await start();
      expect(await app.connections.list(), isEmpty);
      expect(app.backup.lastRestore, LoginCopyRestore.blocked);
    });

    test('a hung marker is bounded and the copy is deleted instead', () async {
      await useShortTimeout();
      await startSignedIn();
      prefs.hangMarker = true;
      final atStatement = <bool>[];
      app.onSignInStatement = () => atStatement.add(usableCopyHolds('"id":"jf-a"'));
      final setsBefore = prefs.markerSets;
      MemoryLogOutput.clearLogs();
      await app.connections.remove('jf-a'); // returns although the marker never answers
      expect(prefs.markerSets - setsBefore, 1);
      expect(logCount('marker write failed (TimeoutException)'), 1);
      expect(atStatement, isNotEmpty);
      expect(atStatement, everyElement(isFalse));
      await app.settle();
      expect(keychain.value ?? '', isNot(contains('"id":"jf-a"')));
    });

    test('a failing marker deletes the copy before the statement', () async {
      await startSignedIn();
      prefs.failMarker = true;
      final atStatement = <bool>[];
      app.onSignInStatement = () => atStatement.add(keychain.value?.contains('"id":"jf-a"') ?? false);
      await app.connections.remove('jf-a');
      expect(atStatement, everyElement(isFalse));
    });

    test('N6: marker and keychain both hanging cost one bounded wait per write sequence', () async {
      await useShortTimeout();
      await startSignedIn();
      prefs.hangMarker = true;
      keychain.stall = Completer<void>();
      final setsBefore = prefs.markerSets;
      MemoryLogOutput.clearLogs();
      await app.bindings.clear();
      await app.connections.clear();
      await app.profiles.clear();
      expect(keychain.stall!.isCompleted, isFalse);
      // The writer waits on exactly these: one marker, then one delete.
      expect(prefs.markerSets - setsBefore, 1);
      expect(logCount('marker write failed (TimeoutException)'), 1);
      expect(logCount('could not mark or delete'), 1, reason: 'one delete wait, not one per statement');
    });

    test('N6: a hung marker with a working keychain costs one wait for a whole sign-out', () async {
      await useShortTimeout();
      await startSignedIn();
      prefs.hangMarker = true;
      final setsBefore = prefs.markerSets;
      MemoryLogOutput.clearLogs();
      for (var i = 0; i < 3; i++) {
        await app.connections.upsert(_jellyfin('jf-n$i'));
        await app.settle(); // each write is mirrored and confirmed before the next
      }
      expect(prefs.markerSets - setsBefore, 1, reason: 'one marker wait for all three writes');
      expect(logCount('marker write failed (TimeoutException)'), 1);
      expect(logCount('could not mark or delete'), 0, reason: 'the deletes were answered at once');
      expect(keychain.value, contains('"id":"jf-n2"'));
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
      prefs.onChange = check;
      keychain.stall = Completer<void>();
      await app.connections.upsert(_jellyfin('jf-b')); // its mirror write waits in the queue
      await pumpEventQueue();
      removalStarted = true;
      await app.connections.remove('jf-a');
      keychain.stall!.complete(); // the old write lands and is confirmed first
      keychain.stall = null;
      await app.settle();
      expect(sawUsable, isFalse);
      expect(keychain.value, isNot(contains('"id":"jf-a"')));
      expect(prefs.markerStored, isFalse, reason: 'cleared once the current state was confirmed');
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

    test('a refused write never clears the marker (P4)', () async {
      await startSignedIn();
      keychain.writeReturnsFalse = true;
      keychain.failDelete = true;
      await app.connections.upsert(_jellyfin('jf-b'));
      await app.settle();
      expect(prefs.markerStored, isTrue);
      keychain.writeReturnsFalse = false;
      keychain.failDelete = false;
    });

    test('a database that does not open leaves no uncaught error and nothing secret in the log (P3)', () async {
      await startSignedIn();
      await kill();
      // Tables present but user_version 0: onCreate fails on every open.
      final raw = AppDatabase.forTesting(NativeDatabase(dbFile));
      await raw.customStatement('PRAGMA user_version = 0');
      await raw.close();
      MemoryLogOutput.clearLogs();
      await start();
      await expectLater(app.connections.list(), throwsA(anything));
      await app.settle();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final logs = MemoryLogOutput.getLogs().map((e) => '${e.message} ${e.error ?? ''}').join('\n');
      expect(logs, contains('TvosLoginBackup: mirror failed'));
      expect(logs, isNot(contains('secret')));
      await kill();
      await purgeCaches();
      await start();
    });

    test('a copy over the size limit is deleted instead of written', () async {
      await startSignedIn();
      await app.profiles.upsert(
        Profile.local(id: 'big', displayName: 'x' * (TvosLoginBackup.maxBytes + 1), createdAt: DateTime(2026)),
      );
      await app.settle();
      expect(keychain.value, isNull);
    });

    test('signing out deletes the copy once the tables are empty', () async {
      await startSignedIn();
      await app.bindings.clear();
      await app.connections.clear();
      await app.profiles.clear();
      await app.settle();
      expect(keychain.value, isNull);
      expect(prefs.markerStored, isFalse);
    });
  });

  test('main.dart opens the tvOS database with the gate and the restore hook', () {
    final source = File('lib/main.dart').readAsStringSync();
    final tvBranch = RegExp(
      r'if \(PlatformDetector\.isAppleTV\(\)\) \{\s*final loginBackup = TvosLoginBackup\(const PleyaKeychain\.deviceOnly\(\)\);\s*'
      r'_appDatabase = AppDatabase\(interceptor: loginBackup\.writeGate, onCreated: loginBackup\.restore\);\s*'
      r'loginBackup\s*\.\.attach\(_appDatabase\)\s*\.\.startMirroring\(\);',
    );
    expect(tvBranch.hasMatch(source), isTrue);
    expect(RegExp(r'AppDatabase\(').allMatches(source).length, 2, reason: 'one tvOS and one other open');
  });
}
