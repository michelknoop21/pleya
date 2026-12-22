import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';

import '../database/app_database.dart';
import '../services/base_shared_preferences_service.dart';
import '../services/credential_vault.dart';
import '../services/pleya_keychain.dart';
import '../utils/app_logger.dart';

/// What the last [TvosLoginBackup.restoreIfNeeded] did. Holds no data.
enum LoginCopyRestore {
  notRun,
  alreadyAttempted,
  notNeeded,
  noCopy,
  blocked,
  readFailed,
  unusable,
  keyChanged,
  insertFailed,
  restored,
}

/// The marker that makes the keychain copy unusable. Set before every
/// change of the sign-in tables, cleared only once the keychain is confirmed
/// to hold the current state (or nothing). Lives outside Caches (prefs).
abstract class LoginCopyMarker {
  Future<bool> isSet();
  Future<void> set();
  Future<void> clear();
}

class _PrefsLoginCopyMarker implements LoginCopyMarker {
  const _PrefsLoginCopyMarker();

  @override
  Future<bool> isSet() async =>
      (await BaseSharedPreferencesService.sharedCache()).getBool(TvosLoginBackup.blockedPrefKey) == true;

  @override
  Future<void> set() async {
    final prefs = await BaseSharedPreferencesService.sharedCache();
    await prefs.setBool(TvosLoginBackup.blockedPrefKey, true);
  }

  @override
  Future<void> clear() async {
    final prefs = await BaseSharedPreferencesService.sharedCache();
    await prefs.remove(TvosLoginBackup.blockedPrefKey);
  }
}

/// Keeps the sign-in state of the Apple TV out of reach of a Caches purge.
///
/// tvOS gives an app no persistent file storage: the database lives under
/// Caches (`tvos/Runner/Plugins/path_provider/PathProviderPlugin.swift`), which
/// the system may empty. Drift then opens a fresh database, every connection
/// is gone and the app falls back to the QR sign-in. This class mirrors the
/// three tables that make up a sign-in (connections, profiles and
/// profile_connections) into one item of the device-only keychain and puts
/// them back when the database comes up empty.
///
/// Security properties:
/// - Tokens go into the keychain as CredentialVault ciphertext: a row that
///   still holds a readable token (pre-vault) is encrypted for the copy first.
///   The pinHash stays a hash. The vault key stays in prefs, never here.
/// - Restore needs the same vault key ([CredentialVault.storedKeyFingerprint]).
///   A reinstall drops the prefs but not the keychain; then the copy is
///   deleted and the user signs in again, as before.
/// - Every write to the three tables, from anywhere, passes [writeGate]: it
///   sets [LoginCopyMarker] before the statement runs, so a copy that no
///   longer matches the database is never used. That covers removals and
///   tightenings (PIN, borrowed, cleared tokens) alike. Only a keychain write
///   or delete confirmed for the current state clears the marker. If the
///   marker cannot be set, the gate deletes the copy instead and retries.
/// - Every keychain call has a time limit ([timeout]); a late answer never
///   restores anything.
/// - Nothing from the rows, the copy or a decode error is logged: only
///   counts, sizes and error types.
class TvosLoginBackup {
  TvosLoginBackup(this._keychain, {Duration timeout = defaultTimeout, LoginCopyMarker? marker})
    : _timeout = timeout,
      _marker = marker ?? const _PrefsLoginCopyMarker();

  final PleyaKeychain _keychain;
  final Duration _timeout;
  final LoginCopyMarker _marker;
  late final AppDatabase _db;

  static const String keychainKey = 'login_backup_v1';

  /// Format of the copy itself; bump when the envelope changes.
  static const int formatVersion = 1;

  static const String blockedPrefKey = 'tvos_login_backup_blocked_v1';

  /// A keychain call takes milliseconds; securityd can stall. Two seconds
  /// bounds the worst extra wait on the splash (one read, only with an empty
  /// database) and on sign-out, and is still far above a normal call.
  static const Duration defaultTimeout = Duration(seconds: 2);

  /// Above this size the copy is not written but deleted. The keychain has
  /// no documented item limit; a sign-in is a few KB.
  static const int maxBytes = 512 * 1024;

  /// Attempts to invalidate the copy when both the marker and the keychain
  /// failed, one per [timeout].
  static const int invalidationRetries = 30;

  @visibleForTesting
  static bool debugTouchesSignIn(String sql) => _SignInWriteGate.touchesSignIn(sql);

  /// The interceptor to open the tvOS database with.
  QueryInterceptor get writeGate => _SignInWriteGate(this);

  void attach(AppDatabase db) => _db = db;

  LoginCopyRestore lastRestore = LoginCopyRestore.notRun;

  StreamSubscription<void>? _subscription;
  bool _restoreAttempted = false;
  bool _restoring = false;
  bool _keepCopyWhileEmpty = false;
  int _generation = 0;
  int _writesInFlight = 0;
  int _seq = 0;
  bool _markerSet = false;
  Future<bool>? _markerPending;
  Timer? _retryTimer;
  int _retriesLeft = 0;
  bool _dirty = false;
  Future<void>? _running;

  /// Puts the copy back when the connections table is empty. Runs inside the
  /// database's beforeOpen ([AppDatabase.onBeforeOpen]), so nothing else in
  /// this process has read the tables yet, and at most once per process.
  /// Never throws; any doubt ends in the normal sign-in screen.
  Future<void> restoreIfNeeded() async {
    if (_restoreAttempted) {
      lastRestore = LoginCopyRestore.alreadyAttempted;
      return;
    }
    _restoreAttempted = true;
    try {
      final any =
          await (_db.selectOnly(_db.connections)
                ..addColumns([_db.connections.id])
                ..limit(1))
              .getSingleOrNull();
      if (any != null) {
        lastRestore = LoginCopyRestore.notNeeded;
        return;
      }
      final marked = await _readMarker();
      if (marked == null) {
        // Cannot tell whether the copy is current: keep it, restore nothing.
        _keepCopyWhileEmpty = true;
        lastRestore = LoginCopyRestore.readFailed;
        return;
      }
      if (marked) {
        // A change was under way when the last copy was made: never use it.
        appLogger.w('TvosLoginBackup: copy marked stale; deleting it');
        await _deleteCopy(_generation);
        lastRestore = LoginCopyRestore.blocked;
        return;
      }

      final String? raw;
      try {
        raw = await _keychain.read(keychainKey).timeout(_timeout);
      } catch (e) {
        // A transient failure: keep the copy, restore nothing in this run.
        _keepCopyWhileEmpty = true;
        appLogger.w('TvosLoginBackup: keychain read failed (${e.runtimeType}); no restore');
        lastRestore = LoginCopyRestore.readFailed;
        return;
      }
      if (raw == null) {
        lastRestore = LoginCopyRestore.noCopy;
        return;
      }

      final snapshot = _decode(raw);
      if (snapshot == null) {
        appLogger.w('TvosLoginBackup: copy unreadable or from another schema; deleting it');
        await _deleteCopy(_generation);
        lastRestore = LoginCopyRestore.unusable;
        return;
      }
      final fingerprint = await CredentialVault.storedKeyFingerprint();
      if (fingerprint == null || fingerprint != snapshot.keyFingerprint) {
        // A reinstall: prefs (and the vault key) are gone, the keychain is not.
        appLogger.i('TvosLoginBackup: vault key changed; deleting copy');
        await _deleteCopy(_generation);
        lastRestore = LoginCopyRestore.keyChanged;
        return;
      }

      _restoring = true;
      try {
        await _db.transaction(() async {
          await _db.batch((b) {
            b.insertAll(_db.connections, snapshot.connections, mode: InsertMode.insertOrReplace);
            b.insertAll(_db.profiles, snapshot.profiles, mode: InsertMode.insertOrReplace);
            b.insertAll(_db.profileConnections, snapshot.profileConnections, mode: InsertMode.insertOrReplace);
          });
        });
      } catch (e) {
        _keepCopyWhileEmpty = true;
        appLogger.w('TvosLoginBackup: restore insert failed (${e.runtimeType}); keeping copy');
        lastRestore = LoginCopyRestore.insertFailed;
        return;
      } finally {
        _restoring = false;
      }
      appLogger.i(
        'TvosLoginBackup: restored ${snapshot.connections.length} connection(s), '
        '${snapshot.profiles.length} profile(s), ${snapshot.profileConnections.length} binding(s)',
      );
      lastRestore = LoginCopyRestore.restored;
    } catch (e) {
      // The database itself failed: not the copy's fault, so keep it.
      _keepCopyWhileEmpty = true;
      appLogger.w('TvosLoginBackup: restore failed (${e.runtimeType}); keeping copy');
      lastRestore = LoginCopyRestore.insertFailed;
    }
  }

  /// Mirror every change of the three tables into the keychain, starting with
  /// the current state.
  void startMirroring() {
    if (_subscription != null) return;
    _subscription = _db
        .tableUpdates(TableUpdateQuery.onAllTables([_db.connections, _db.profiles, _db.profileConnections]))
        .listen((_) => _schedule());
    _schedule();
  }

  Future<void> dispose() async {
    _retryTimer?.cancel();
    await _subscription?.cancel();
    _subscription = null;
  }

  /// Completes once every scheduled mirror write has run.
  @visibleForTesting
  Future<void> debugIdle() async {
    while (_running != null || _inFlight.isNotEmpty) {
      await Future.wait([?_running, ..._inFlight]);
    }
  }

  /// Keychain calls whose answer (and marker follow-up) is still out.
  final Set<Future<void>> _inFlight = {};

  Future<bool> _track(Future<bool> confirmed) {
    late final Future<void> tracked;
    tracked = confirmed.then<void>((_) {}).whenComplete(() => _inFlight.remove(tracked));
    _inFlight.add(tracked);
    return confirmed;
  }

  // ---- write gate -------------------------------------------------------

  Future<T> _gatedWrite<T>(Future<T> Function() run) async {
    if (_restoring) return run();
    _writesInFlight++;
    _generation++;
    try {
      await _invalidateCopy();
      return await run();
    } finally {
      _writesInFlight--;
      _schedule();
    }
  }

  Future<void> _invalidateCopy() async {
    if (await _setMarker()) return;
    // The marker is out of reach: delete the copy itself before the change.
    if (await _deleteCopy(_generation)) return;
    appLogger.w('TvosLoginBackup: could not mark or delete the copy; retrying');
    _startInvalidationRetries();
  }

  Future<bool> _setMarker() {
    if (_markerSet) return Future.value(true);
    return _markerPending ??= () async {
      try {
        await _marker.set().timeout(_timeout);
        _markerSet = true;
        return true;
      } catch (e) {
        appLogger.w('TvosLoginBackup: marker write failed (${e.runtimeType})');
        return false;
      } finally {
        _markerPending = null;
      }
    }();
  }

  /// Null when the marker cannot be read.
  Future<bool?> _readMarker() async {
    if (_markerSet) return true;
    try {
      return await _marker.isSet().timeout(_timeout);
    } catch (_) {
      return null;
    }
  }

  void _startInvalidationRetries() {
    _retriesLeft = invalidationRetries;
    _retryTimer ??= Timer.periodic(_timeout, (timer) async {
      if (_retriesLeft-- <= 0) {
        timer.cancel();
        _retryTimer = null;
        appLogger.w('TvosLoginBackup: gave up invalidating the copy');
        return;
      }
      if (await _setMarker() || await _deleteCopy(_generation)) {
        timer.cancel();
        _retryTimer = null;
      }
    });
  }

  /// Clears the marker after a keychain operation [seq], dispatched for
  /// generation [generation], was confirmed: only if nothing was dispatched
  /// or changed since, so the keychain holds exactly the current state.
  Future<void> _onConfirmed(int seq, int generation) async {
    if (seq != _seq || !_isCurrent(generation) || _markerPending != null) return;
    if (!_markerSet && await _readMarker() == false) return;
    if (seq != _seq || !_isCurrent(generation) || _markerPending != null) return;
    _markerSet = false;
    try {
      await _marker.clear().timeout(_timeout);
    } catch (e) {
      appLogger.w('TvosLoginBackup: marker clear failed (${e.runtimeType})');
    }
  }

  /// Dispatches a delete now; true once the keychain confirmed it in time.
  Future<bool> _deleteCopy(int generation) {
    final seq = ++_seq;
    final confirmed = _keychain
        .delete(keychainKey)
        .then((_) async {
          await _onConfirmed(seq, generation);
          return true;
        })
        .catchError((Object e) {
          appLogger.w('TvosLoginBackup: keychain delete failed (${e.runtimeType})');
          return false;
        });
    return _track(confirmed).timeout(
      _timeout,
      onTimeout: () {
        appLogger.w('TvosLoginBackup: keychain delete timed out');
        return false;
      },
    );
  }

  Future<bool> _writeCopy(String encoded, int generation) {
    final seq = ++_seq;
    final confirmed = _keychain
        .write(keychainKey, encoded)
        .then((ok) async {
          if (ok) await _onConfirmed(seq, generation);
          return ok;
        })
        .catchError((Object e) {
          appLogger.w('TvosLoginBackup: keychain write failed (${e.runtimeType})');
          return false;
        });
    return _track(confirmed).timeout(
      _timeout,
      onTimeout: () {
        appLogger.w('TvosLoginBackup: keychain write timed out');
        return false;
      },
    );
  }

  // ---- mirror -----------------------------------------------------------

  void _schedule() {
    _dirty = true;
    // The root zone: a gated write inside a database transaction must not
    // pull the mirror's read into that transaction.
    _running ??= Zone.root.run(_drain).whenComplete(() => _running = null);
  }

  Future<void> _drain() async {
    while (_dirty) {
      _dirty = false;
      try {
        await _mirrorOnce();
      } catch (e) {
        // The marker already guards a copy that fell behind; a database or
        // encoding error alone is no reason to drop a good copy.
        appLogger.w('TvosLoginBackup: mirror failed (${e.runtimeType})');
      }
    }
  }

  Future<void> _mirrorOnce() async {
    if (_writesInFlight > 0) return; // the write schedules a fresh run
    final generation = _generation;
    final (connections, profiles, bindings) = await _db.transaction(
      () async => (
        await _db.select(_db.connections).get(),
        await _db.select(_db.profiles).get(),
        await _db.select(_db.profileConnections).get(),
      ),
    );
    if (!_isCurrent(generation)) return;
    if (connections.isEmpty) {
      if (_keepCopyWhileEmpty) return;
      await _deleteCopy(generation);
      return;
    }
    // Protect first: a pre-vault row may be what creates the vault key.
    final protectedConnections = [for (final r in connections) await _protectedConnection(r)];
    final protectedBindings = [for (final r in bindings) await _protectedBinding(r)];
    final fingerprint = await CredentialVault.storedKeyFingerprint();
    if (fingerprint == null) {
      if (_isCurrent(generation)) await _deleteCopy(generation);
      return;
    }
    final encoded = jsonEncode({
      'v': formatVersion,
      'db': _db.schemaVersion,
      'kf': fingerprint,
      'connections': protectedConnections,
      'profiles': [for (final r in profiles) r.toJson()],
      'profileConnections': protectedBindings,
    });
    final size = utf8.encode(encoded).length;
    if (size > maxBytes) {
      appLogger.w('TvosLoginBackup: copy of $size bytes exceeds $maxBytes; deleting it');
      if (_isCurrent(generation)) await _deleteCopy(generation);
      return;
    }
    // Check and dispatch in one synchronous stretch: the platform message is
    // posted before the first await inside write(), so a gated write that
    // starts after this check comes after this keychain write.
    if (!_isCurrent(generation)) return;
    if (await _writeCopy(encoded, generation)) {
      _keepCopyWhileEmpty = false;
    } else if (_isCurrent(generation)) {
      // Behind the failed or hung write in the keychain queue.
      await _deleteCopy(generation);
    }
  }

  Future<Map<String, dynamic>> _protectedConnection(ConnectionRow row) async {
    final json = row.toJson();
    final config = jsonDecode(row.configJson) as Map<String, dynamic>;
    json['configJson'] = jsonEncode(await CredentialVault.protectConnectionConfig(row.kind, config));
    return json;
  }

  Future<Map<String, dynamic>> _protectedBinding(ProfileConnectionRow row) async {
    final json = row.toJson();
    if (row.userToken.isNotEmpty) json['userToken'] = await CredentialVault.protect(row.userToken);
    return json;
  }

  bool _isCurrent(int generation) => generation == _generation && _writesInFlight == 0;

  _Snapshot? _decode(String raw) {
    try {
      final json = jsonDecode(raw);
      if (json is! Map<String, dynamic>) return null;
      if (json['v'] != formatVersion || json['db'] != _db.schemaVersion) return null;
      final kf = json['kf'];
      if (kf is! String || kf.isEmpty) return null;
      List<Map<String, dynamic>> list(String key) =>
          (json[key] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      final connections = list('connections').map(ConnectionRow.fromJson).toList();
      if (connections.isEmpty) return null;
      return _Snapshot(
        keyFingerprint: kf,
        connections: connections,
        profiles: list('profiles').map(ProfileRow.fromJson).toList(),
        profileConnections: list('profileConnections').map(ProfileConnectionRow.fromJson).toList(),
      );
    } catch (_) {
      // A decode error can quote the input; never log it.
      return null;
    }
  }
}

/// Routes every statement that writes connections, profiles or
/// profile_connections through [TvosLoginBackup._gatedWrite].
class _SignInWriteGate extends QueryInterceptor {
  _SignInWriteGate(this._backup);

  final TvosLoginBackup _backup;

  static final _write = RegExp(
    r'^\s*(?:INSERT(?:\s+OR\s+\w+)?\s+INTO|REPLACE\s+INTO|UPDATE(?:\s+OR\s+\w+)?|DELETE\s+FROM)\s+'
    r'["`\[]?(?:connections|profiles|profile_connections)["`\]]?(?=[\s(;]|$)',
    caseSensitive: false,
  );

  static bool touchesSignIn(String sql) => _write.hasMatch(sql);

  @override
  Future<int> runInsert(QueryExecutor executor, String statement, List<Object?> args) => touchesSignIn(statement)
      ? _backup._gatedWrite(() => super.runInsert(executor, statement, args))
      : super.runInsert(executor, statement, args);

  @override
  Future<int> runUpdate(QueryExecutor executor, String statement, List<Object?> args) => touchesSignIn(statement)
      ? _backup._gatedWrite(() => super.runUpdate(executor, statement, args))
      : super.runUpdate(executor, statement, args);

  @override
  Future<int> runDelete(QueryExecutor executor, String statement, List<Object?> args) => touchesSignIn(statement)
      ? _backup._gatedWrite(() => super.runDelete(executor, statement, args))
      : super.runDelete(executor, statement, args);

  @override
  Future<void> runCustom(QueryExecutor executor, String statement, List<Object?> args) => touchesSignIn(statement)
      ? _backup._gatedWrite(() => super.runCustom(executor, statement, args))
      : super.runCustom(executor, statement, args);

  @override
  Future<List<Map<String, Object?>>> runSelect(QueryExecutor executor, String statement, List<Object?> args) =>
      touchesSignIn(statement) // INSERT/UPDATE/DELETE ... RETURNING
      ? _backup._gatedWrite(() => super.runSelect(executor, statement, args))
      : super.runSelect(executor, statement, args);

  @override
  Future<void> runBatched(QueryExecutor executor, BatchedStatements statements) =>
      statements.statements.any(touchesSignIn)
      ? _backup._gatedWrite(() => super.runBatched(executor, statements))
      : super.runBatched(executor, statements);
}

class _Snapshot {
  const _Snapshot({
    required this.keyFingerprint,
    required this.connections,
    required this.profiles,
    required this.profileConnections,
  });

  final String keyFingerprint;
  final List<ConnectionRow> connections;
  final List<ProfileRow> profiles;
  final List<ProfileConnectionRow> profileConnections;
}
