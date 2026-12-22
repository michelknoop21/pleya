import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';

import '../database/app_database.dart';
import '../services/base_shared_preferences_service.dart';
import '../services/credential_vault.dart';
import '../services/pleya_keychain.dart';
import '../utils/app_logger.dart';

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
/// - The rows are copied as stored: tokens stay CredentialVault ciphertext,
///   the pinHash stays a hash. The vault key stays in prefs, never here.
/// - Restore needs the same vault key ([CredentialVault.storedKeyFingerprint]).
///   A reinstall drops the prefs but not the keychain; then the backup is
///   deleted and the user signs in again, as before.
/// - Every removal from the three tables runs through [guardRemoval], which
///   deletes the backup before the rows go and blocks any mirror write that
///   read the tables before the removal. A failed delete leaves a block marker
///   in prefs so a later restore refuses (fail-closed).
/// - Nothing from the rows, the backup or a decode error is logged: only
///   counts, sizes and error types.
class TvosLoginBackup {
  TvosLoginBackup(this._db, this._keychain);

  final AppDatabase _db;
  final PleyaKeychain _keychain;

  static const String keychainKey = 'login_backup_v1';

  /// Format of the backup itself; bump when the envelope changes.
  static const int formatVersion = 1;

  /// Set when the backup could not be deleted after a removal; restore
  /// refuses while it is set.
  static const String blockedPrefKey = 'tvos_login_backup_blocked_v1';

  /// Above this size the backup is not written but deleted. The keychain has
  /// no documented item limit; a sign-in is a few KB, so this only guards
  /// against something unexpected landing in these tables.
  static const int maxBytes = 512 * 1024;

  static TvosLoginBackup? _installed;
  static TvosLoginBackup? get installed => _installed;

  /// Wire the app-wide instance (tvOS only; elsewhere nothing installs one).
  static void install(TvosLoginBackup backup) => _installed = backup;

  @visibleForTesting
  static void debugUninstall() {
    _installed?._subscription?.cancel();
    _installed = null;
  }

  /// Run a removal from connections, profiles or profile_connections. With no
  /// backup installed it just runs [remove].
  static Future<T> guardRemoval<T>(Future<T> Function() remove) {
    final backup = _installed;
    return backup == null ? remove() : backup._guard(remove);
  }

  StreamSubscription<void>? _subscription;
  bool _restoreAttempted = false;
  int _generation = 0;
  int _removalsInFlight = 0;
  bool _dirty = false;
  Future<void>? _running;

  /// Puts the backup back when the connections table is empty. Runs at most
  /// once per process, so a sign-out that returns to setup never restores.
  /// Never throws; any doubt ends in the normal sign-in screen.
  Future<bool> restoreIfNeeded() async {
    if (_restoreAttempted) return false;
    _restoreAttempted = true;
    try {
      final any =
          await (_db.selectOnly(_db.connections)
                ..addColumns([_db.connections.id])
                ..limit(1))
              .getSingleOrNull();
      if (any != null) return false;

      final String? raw;
      try {
        raw = await _keychain.read(keychainKey);
      } catch (e) {
        appLogger.w('TvosLoginBackup: keychain read failed (${e.runtimeType}); no restore');
        return false;
      }
      if (raw == null) return false;

      final prefs = await BaseSharedPreferencesService.sharedCache();
      if (prefs.getBool(blockedPrefKey) == true) {
        appLogger.w('TvosLoginBackup: backup blocked after a failed removal; deleting it');
        await _deleteBackup();
        return false;
      }

      final snapshot = _decode(raw);
      if (snapshot == null) {
        appLogger.w('TvosLoginBackup: backup unreadable or from another schema; deleting it');
        await _deleteBackup();
        return false;
      }
      final fingerprint = await CredentialVault.storedKeyFingerprint();
      if (fingerprint == null || fingerprint != snapshot.keyFingerprint) {
        // A reinstall: prefs (and the vault key) are gone, the keychain is not.
        appLogger.i('TvosLoginBackup: vault key changed; deleting backup');
        await _deleteBackup();
        return false;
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
      return true;
    } catch (e) {
      appLogger.w('TvosLoginBackup: restore failed (${e.runtimeType}); deleting backup');
      await _deleteBackup();
      return false;
    }
  }

  /// Mirror every change of the three tables into the keychain, starting with
  /// the current state. Call after [restoreIfNeeded].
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

  /// Completes once every scheduled mirror write has run.
  @visibleForTesting
  Future<void> debugIdle() async {
    while (_running != null) {
      await _running;
    }
  }

  void _schedule() {
    _dirty = true;
    _running ??= _drain().whenComplete(() => _running = null);
  }

  Future<void> _drain() async {
    while (_dirty) {
      _dirty = false;
      try {
        await _mirrorOnce();
      } catch (e) {
        appLogger.w('TvosLoginBackup: mirror failed (${e.runtimeType}); deleting backup');
        await _deleteBackup();
      }
    }
  }

  Future<void> _mirrorOnce() async {
    if (_removalsInFlight > 0) return; // the removal schedules a fresh write
    final generation = _generation;
    final (connections, profiles, bindings) = await _db.transaction(
      () async => (
        await _db.select(_db.connections).get(),
        await _db.select(_db.profiles).get(),
        await _db.select(_db.profileConnections).get(),
      ),
    );
    if (connections.isEmpty) {
      if (_isCurrent(generation)) await _deleteBackup();
      return;
    }
    final fingerprint = await CredentialVault.storedKeyFingerprint();
    if (fingerprint == null) {
      if (_isCurrent(generation)) await _deleteBackup();
      return;
    }
    final encoded = jsonEncode({
      'v': formatVersion,
      'db': _db.schemaVersion,
      'kf': fingerprint,
      'connections': [for (final r in connections) r.toJson()],
      'profiles': [for (final r in profiles) r.toJson()],
      'profileConnections': [for (final r in bindings) r.toJson()],
    });
    final size = utf8.encode(encoded).length;
    if (size > maxBytes) {
      appLogger.w('TvosLoginBackup: backup of $size bytes exceeds $maxBytes; deleting it');
      if (_isCurrent(generation)) await _deleteBackup();
      return;
    }
    // Check and dispatch in one synchronous stretch: the platform message is
    // posted before the first await inside write(), so a removal that starts
    // after this check sends its delete after this write.
    if (!_isCurrent(generation)) return;
    final written = await _keychain.write(keychainKey, encoded);
    if (!written) throw StateError('keychain refused the backup');
    if (_isCurrent(generation)) {
      final prefs = await BaseSharedPreferencesService.sharedCache();
      if (prefs.getBool(blockedPrefKey) == true) await prefs.remove(blockedPrefKey);
    }
  }

  bool _isCurrent(int generation) => generation == _generation && _removalsInFlight == 0;

  Future<T> _guard<T>(Future<T> Function() remove) async {
    _removalsInFlight++;
    _generation++;
    try {
      await _deleteBackup();
      return await remove();
    } finally {
      _removalsInFlight--;
      _schedule();
    }
  }

  /// Delete the backup; on failure leave the block marker so no restore uses
  /// what is left.
  Future<void> _deleteBackup() async {
    try {
      await _keychain.delete(keychainKey);
    } catch (e) {
      appLogger.w('TvosLoginBackup: keychain delete failed (${e.runtimeType}); blocking restore');
      try {
        final prefs = await BaseSharedPreferencesService.sharedCache();
        await prefs.setBool(blockedPrefKey, true);
      } catch (e2) {
        appLogger.w('TvosLoginBackup: could not set the block marker (${e2.runtimeType})');
      }
    }
  }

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
