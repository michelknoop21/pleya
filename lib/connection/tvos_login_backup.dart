import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';

import '../database/app_database.dart';
import '../services/base_shared_preferences_service.dart';
import '../services/credential_vault.dart';
import '../services/pleya_keychain.dart';
import '../utils/app_logger.dart';

/// What [TvosLoginBackup.restore] did. Holds no data.
enum LoginCopyRestore { notRun, noCopy, blocked, readFailed, unusable, keyChanged, insertFailed, restored }

/// Keeps the sign-in of the Apple TV out of reach of a Caches purge.
///
/// tvOS gives an app no persistent file storage: the database lives under
/// Caches (`tvos/Runner/Plugins/path_provider/PathProviderPlugin.swift`), which
/// the system may empty. Drift then creates a fresh database and the app falls
/// back to the QR sign-in. This class mirrors connections, profiles and
/// profile_connections into one item of the device-only keychain and puts
/// them back when, and only when, the database file was just created.
///
/// Security properties:
/// - Restore runs only for a database that did not exist ([AppDatabase]
///   calls it from beforeOpen when `wasCreated`). A sign-out leaves the file
///   in place, so even a copy that was never invalidated (an older build that
///   knows no copy, a lost marker) cannot bring a signed-out account back
///   unless Caches is purged as well. One attempt per created database: a
///   failed or timed-out read means signing in again.
/// - Tokens go in as CredentialVault ciphertext, also for a pre-vault row that
///   still holds a readable token. The vault key stays in prefs; restore needs
///   the same key, so after a reinstall the copy is deleted.
/// - Every statement that may write one of the three tables passes
///   [writeGate]. Once per write sequence it sets a prefs marker that makes the
///   copy unusable, or, if the marker fails, deletes the copy. Recognition is
///   fail-closed: anything but a SELECT/PRAGMA that names one of the tables
///   counts as a write. Migrations and beforeOpen run outside the gate.
/// - Only a keychain write or delete confirmed with no write in between
///   clears the marker. Every keychain call and the marker have [timeout].
/// - Logs hold counts, sizes and error types only.
///
/// Residual: a failed marker is enough. From then on, for this process, only
/// one delete per write sequence guards the copy, so a mirror
/// write sent before a later write of that sequence can land unmarked (or the
/// delete hangs). Such a copy comes back only if the app dies in that window,
/// normally milliseconds, and Caches is purged before the next start, which
/// otherwise mirrors the current state.
class TvosLoginBackup {
  TvosLoginBackup(this._keychain, {Duration timeout = defaultTimeout}) : _timeout = timeout;

  final PleyaKeychain _keychain;
  final Duration _timeout;
  late final AppDatabase _db;

  static const String keychainKey = 'login_backup_v1';
  static const int formatVersion = 1;
  static const String blockedPrefKey = 'tvos_login_backup_blocked_v1';

  /// A keychain call takes milliseconds; securityd can stall. Two seconds is
  /// far above normal and bounds the wait: on a start with a fresh database a
  /// read (plus a delete for a copy it rejects), and once per write sequence
  /// the marker (plus a delete if the marker fails).
  static const Duration defaultTimeout = Duration(seconds: 2);

  /// The keychain has no documented item limit; a sign-in is a few KB.
  static const int maxBytes = 512 * 1024;

  QueryInterceptor get writeGate => _SignInWriteGate(this);

  void attach(AppDatabase db) => _db = db;

  LoginCopyRestore lastRestore = LoginCopyRestore.notRun;

  StreamSubscription<void>? _subscription;
  int _generation = 0;
  int _writesInFlight = 0;
  Future<void>? _invalidation;
  bool _markerBroken = false;
  bool _dirty = false;
  Future<void>? _running;
  final Set<Future<void>> _inFlight = {};

  @visibleForTesting
  static bool debugTouchesSignIn(String sql) => _SignInWriteGate.touchesSignIn(sql);

  /// Puts the copy back into a database that was just created. Never throws.
  Future<void> restore() async {
    try {
      final prefs = await BaseSharedPreferencesService.sharedCache();
      if (prefs.getBool(blockedPrefKey) == true) {
        appLogger.w('TvosLoginBackup: copy marked stale; deleting it');
        await _deleteCopy(_generation);
        lastRestore = LoginCopyRestore.blocked;
        return;
      }
      final String? raw;
      try {
        raw = await _keychain.read(keychainKey).timeout(_timeout);
      } catch (e) {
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
        appLogger.i('TvosLoginBackup: vault key changed; deleting copy');
        await _deleteCopy(_generation);
        lastRestore = LoginCopyRestore.keyChanged;
        return;
      }
      await _db.transaction(() async {
        await _db.batch((b) {
          b.insertAll(_db.connections, snapshot.connections, mode: InsertMode.insertOrReplace);
          b.insertAll(_db.profiles, snapshot.profiles, mode: InsertMode.insertOrReplace);
          b.insertAll(_db.profileConnections, snapshot.profileConnections, mode: InsertMode.insertOrReplace);
        });
      });
      appLogger.i(
        'TvosLoginBackup: restored ${snapshot.connections.length} connection(s), '
        '${snapshot.profiles.length} profile(s), ${snapshot.profileConnections.length} binding(s)',
      );
      lastRestore = LoginCopyRestore.restored;
    } catch (e) {
      appLogger.w('TvosLoginBackup: restore failed (${e.runtimeType})');
      lastRestore = LoginCopyRestore.insertFailed;
    }
  }

  /// Mirror every change of the three tables, starting with the current state.
  void startMirroring() {
    if (_subscription != null) return;
    _subscription = _db
        .tableUpdates(TableUpdateQuery.onAllTables([_db.connections, _db.profiles, _db.profileConnections]))
        .listen((_) => _schedule());
    _schedule();
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
    _subscription = null;
  }

  /// Completes once every scheduled mirror write and keychain answer is in.
  @visibleForTesting
  Future<void> debugIdle() async {
    while (_running != null || _inFlight.isNotEmpty) {
      await Future.wait([?_running, ..._inFlight]);
    }
  }

  // ---- write gate -------------------------------------------------------

  Future<T> _gatedWrite<T>(Future<T> Function() run) async {
    // A keychain answer for anything dispatched before this write is stale.
    // Later dispatches need no bump: a mirror skips while a write runs, and a
    // delete that ran with or after this write leaves nothing to restore.
    _generation++;
    _writesInFlight++;
    try {
      await (_invalidation ??= _invalidate());
      return await run();
    } finally {
      _writesInFlight--;
      _schedule();
    }
  }

  /// One bounded attempt per write sequence (see [_onConfirmed]); concurrent
  /// writes await the same attempt. After one failure the marker is skipped
  /// for this process: a confirmed keychain state follows within the same
  /// write, so releasing it there would make a hung prefs store cost a wait
  /// per statement again (N6).
  Future<void> _invalidate() async {
    if (!_markerBroken) {
      try {
        final prefs = await BaseSharedPreferencesService.sharedCache();
        await prefs.setBool(blockedPrefKey, true).timeout(_timeout);
        return;
      } catch (e) {
        _markerBroken = true;
        appLogger.w('TvosLoginBackup: marker write failed (${e.runtimeType}); deleting copy');
      }
    }
    if (!await _deleteCopy(_generation)) {
      appLogger.w('TvosLoginBackup: could not mark or delete the copy');
    }
  }

  // ---- keychain ---------------------------------------------------------

  /// After a confirmed keychain operation: with no write since it was
  /// dispatched, the keychain holds the current state (or nothing). That ends
  /// the write sequence: the next write invalidates again.
  void _onConfirmed(int generation) {
    if (generation != _generation) return;
    _invalidation = null;
    unawaited(
      BaseSharedPreferencesService.sharedCache()
          .then((prefs) => prefs.remove(blockedPrefKey))
          .timeout(_timeout)
          .catchError((Object e) => appLogger.w('TvosLoginBackup: marker clear failed (${e.runtimeType})')),
    );
  }

  Future<bool> _deleteCopy(int generation) =>
      _call('delete', _keychain.delete(keychainKey).then((_) => true), generation);

  Future<bool> _writeCopy(String encoded, int generation) =>
      _call('write', _keychain.write(keychainKey, encoded), generation);

  /// True once the keychain confirmed [call] within [timeout].
  Future<bool> _call(String what, Future<bool> call, int generation) {
    final confirmed = call
        .then((ok) {
          if (ok) _onConfirmed(generation);
          return ok;
        })
        .catchError((Object e) {
          appLogger.w('TvosLoginBackup: keychain $what failed (${e.runtimeType})');
          return false;
        });
    late final Future<void> tracked;
    tracked = confirmed.whenComplete(() => _inFlight.remove(tracked));
    _inFlight.add(tracked);
    return confirmed.timeout(
      _timeout,
      onTimeout: () {
        appLogger.w('TvosLoginBackup: keychain $what timed out');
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
        // Type only: a database error can quote rows.
        appLogger.w('TvosLoginBackup: mirror failed (${e.runtimeType})');
      }
    }
  }

  Future<void> _mirrorOnce() async {
    // Mid-write the tables may not show the write yet; the write reschedules.
    if (_writesInFlight > 0) return;
    final generation = _generation;
    final (connections, profiles, bindings) = await _db.transaction(
      () async => (
        await _db.select(_db.connections).get(),
        await _db.select(_db.profiles).get(),
        await _db.select(_db.profileConnections).get(),
      ),
    );
    // Protect first: a pre-vault row may be what creates the vault key.
    final protectedConnections = [for (final r in connections) await _protectedConnection(r)];
    final protectedBindings = [for (final r in bindings) await _protectedBinding(r)];
    final fingerprint = await CredentialVault.storedKeyFingerprint();
    final encoded = jsonEncode({
      'v': formatVersion,
      'db': _db.schemaVersion,
      'kf': fingerprint,
      'connections': protectedConnections,
      'profiles': [for (final r in profiles) r.toJson()],
      'profileConnections': protectedBindings,
    });
    final size = utf8.encode(encoded).length;
    if (connections.isEmpty || fingerprint == null || size > maxBytes) {
      if (size > maxBytes) appLogger.w('TvosLoginBackup: copy of $size bytes exceeds $maxBytes; deleting it');
      await _deleteCopy(generation);
    } else if (!await _writeCopy(encoded, generation)) {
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

  /// The three copied tables have not changed since this schema, so an update
  /// can still read the copy the previous version made. Raise it with the
  /// first change to one of them.
  static const _oldestReadableSchema = 23;

  bool _readableSchema(Object? schema) =>
      schema is int && schema >= _oldestReadableSchema && schema <= _db.schemaVersion;

  _Snapshot? _decode(String raw) {
    try {
      final json = jsonDecode(raw);
      if (json is! Map<String, dynamic>) return null;
      if (json['v'] != formatVersion || !_readableSchema(json['db'])) return null;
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

/// Routes every statement that may write connections, profiles or
/// profile_connections through [TvosLoginBackup._gatedWrite].
class _SignInWriteGate extends QueryInterceptor {
  _SignInWriteGate(this._backup);

  final TvosLoginBackup _backup;

  static final _table = RegExp(r'\b(?:connections|profiles|profile_connections)\b', caseSensitive: false);
  static final _read = RegExp(r'^\s*(?:SELECT|PRAGMA)\b', caseSensitive: false);

  /// Fail-closed: whatever names one of the tables and is not plainly a read.
  static bool touchesSignIn(String sql) => _table.hasMatch(sql) && !_read.hasMatch(sql);

  Future<T> _gate<T>(bool touches, Future<T> Function() run) => touches ? _backup._gatedWrite(run) : run();

  @override
  Future<int> runInsert(QueryExecutor executor, String statement, List<Object?> args) =>
      _gate(touchesSignIn(statement), () => super.runInsert(executor, statement, args));

  @override
  Future<int> runUpdate(QueryExecutor executor, String statement, List<Object?> args) =>
      _gate(touchesSignIn(statement), () => super.runUpdate(executor, statement, args));

  @override
  Future<int> runDelete(QueryExecutor executor, String statement, List<Object?> args) =>
      _gate(touchesSignIn(statement), () => super.runDelete(executor, statement, args));

  @override
  Future<void> runCustom(QueryExecutor executor, String statement, List<Object?> args) =>
      _gate(touchesSignIn(statement), () => super.runCustom(executor, statement, args));

  @override
  Future<List<Map<String, Object?>>> runSelect(QueryExecutor executor, String statement, List<Object?> args) =>
      _gate(touchesSignIn(statement), () => super.runSelect(executor, statement, args));

  @override
  Future<void> runBatched(QueryExecutor executor, BatchedStatements statements) =>
      _gate(statements.statements.any(touchesSignIn), () => super.runBatched(executor, statements));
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
