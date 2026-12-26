import 'dart:convert';
import 'dart:isolate';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';
import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../models/plex/plex_home_user.dart';
import '../services/credential_vault.dart';
import '../services/reconnect_backoff.dart';
import '../utils/app_logger.dart';

/// What this device can say about a Plex Home user's PIN without plex.tv.
enum PlexPinProofState {
  /// The PIN was never entered online here.
  none,

  /// A PIN can be checked.
  usable,

  /// The user has a PIN, but the one on file is no longer valid or readable.
  /// Only an entry that plex.tv accepts opens this again.
  closed,
}

enum PlexPinCheck { match, mismatch, unavailable, wait }

/// Lets a Plex Home PIN be checked while plex.tv is out of reach, after it was
/// accepted online once (owner decision, 25 December 2026). Only for opening a
/// profile; managing one always asks plex.tv.
///
/// What is stored is an Argon2id derivation with its own random salt, encrypted
/// by [CredentialVault], in the app database: not in preferences, and in none
/// of the things that leave the device (iCloud sync, the settings export, the
/// Android backup, the tvOS sign-in copy). Four digits stay few, so the slow
/// derivation raises the price of guessing on a copied database; it does not
/// make it impossible.
///
/// Never logs a PIN, a derivation or a user.
class PlexPinProofStore {
  PlexPinProofStore(this._db, {ReconnectBackoff? attempts}) : _attempts = attempts ?? ReconnectBackoff();

  final AppDatabase _db;

  /// Wrong entries wait as an unreachable server does: from the second one on
  /// 10 seconds, doubling up to two minutes. Kept in memory.
  final ReconnectBackoff _attempts;

  // OWASP's 19 MiB for Argon2id with one pass extra. Stored with the value, so
  // a later change keeps reading older rows.
  static const _memory = 19456;
  static const _iterations = 3;
  static final _random = Random.secure();

  Future<PlexPinProofState> state(String connectionId, String homeUserUuid) async {
    final row = await _row(connectionId, homeUserUuid);
    if (row == null) return PlexPinProofState.none;
    return await _reveal(row) == null ? PlexPinProofState.closed : PlexPinProofState.usable;
  }

  /// plex.tv accepted [pin]: replaces what was on file. A failed write leaves
  /// the older value, which the next refusal by Plex closes.
  Future<void> accepted(String connectionId, String homeUserUuid, String pin) async {
    _attempts.succeeded(_key(connectionId, homeUserUuid));
    try {
      final salt = List<int>.generate(16, (_) => _random.nextInt(256));
      final hash = await _derive(homeUserUuid, pin, salt: salt, memory: _memory, iterations: _iterations);
      final proof = await CredentialVault.protect(
        jsonEncode({'s': base64Encode(salt), 'h': base64Encode(hash), 'm': _memory, 't': _iterations}),
      );
      await _write(connectionId, homeUserUuid, proof);
    } catch (e) {
      appLogger.w('PlexPinProofStore: value not saved (${e.runtimeType})');
    }
  }

  /// plex.tv refused [pin]. If it is the one on file, the PIN was changed at
  /// Plex and the value goes; the row stays, so the profile does not fall back
  /// to opening as if it never had a PIN. Any other PIN was a wrong entry.
  Future<void> refused(String connectionId, String homeUserUuid, String pin) async {
    try {
      final row = await _row(connectionId, homeUserUuid);
      if (row == null) return;
      final proof = await _reveal(row);
      if (proof == null || !await _matches(proof, homeUserUuid, pin)) return;
      await _write(connectionId, homeUserUuid, '');
    } catch (e) {
      appLogger.w('PlexPinProofStore: refused value not cleared (${e.runtimeType})');
    }
  }

  /// Checks [pin] against the value on file. [waitLeft] says how long
  /// [PlexPinCheck.wait] still lasts.
  Future<PlexPinCheck> check(String connectionId, String homeUserUuid, String pin) async {
    final key = _key(connectionId, homeUserUuid);
    final row = await _row(connectionId, homeUserUuid);
    final proof = row == null ? null : await _reveal(row);
    if (proof == null) return PlexPinCheck.unavailable;
    if (_attempts.remaining(key) != null) return PlexPinCheck.wait;
    final bool matches;
    try {
      matches = await _matches(proof, homeUserUuid, pin);
    } catch (e) {
      appLogger.w('PlexPinProofStore: check failed (${e.runtimeType})');
      return PlexPinCheck.unavailable;
    }
    if (matches) {
      _attempts.succeeded(key);
      return PlexPinCheck.match;
    }
    _attempts.failed(key);
    return PlexPinCheck.mismatch;
  }

  Duration? waitLeft(String connectionId, String homeUserUuid) => _attempts.remaining(_key(connectionId, homeUserUuid));

  /// Applies a fresh answer from plex.tv: a user who left the Home or no
  /// longer has a PIN keeps no value here. An empty list says nothing: an
  /// account always has at least its own user.
  Future<void> reconcile(String connectionId, List<PlexHomeUser> users) async {
    if (users.isEmpty) return;
    final keep = [
      for (final user in users)
        if (user.protected) user.uuid,
    ];
    await (_db.delete(
      _db.plexPinProofs,
    )..where((t) => t.connectionId.equals(connectionId) & t.homeUserUuid.isNotIn(keep))).go();
  }

  Future<void> clear() async {
    _attempts.reset();
    await _db.delete(_db.plexPinProofs).go();
  }

  static String _key(String connectionId, String homeUserUuid) => '$connectionId/$homeUserUuid';

  Future<PlexPinProofRow?> _row(String connectionId, String homeUserUuid) => (_db.select(
    _db.plexPinProofs,
  )..where((t) => t.connectionId.equals(connectionId) & t.homeUserUuid.equals(homeUserUuid))).getSingleOrNull();

  Future<void> _write(String connectionId, String homeUserUuid, String proof) => _db
      .into(_db.plexPinProofs)
      .insertOnConflictUpdate(
        PlexPinProofsCompanion(
          connectionId: Value(connectionId),
          homeUserUuid: Value(homeUserUuid),
          proof: Value(proof),
        ),
      );

  /// The stored value, or null when it is empty, not from the vault, or not
  /// readable with this install's key.
  Future<_Proof?> _reveal(PlexPinProofRow row) async {
    if (!CredentialVault.isProtected(row.proof)) return null;
    try {
      final json = jsonDecode(await CredentialVault.reveal(row.proof)) as Map<String, dynamic>;
      return (
        salt: base64Decode(json['s'] as String),
        hash: base64Decode(json['h'] as String),
        memory: json['m'] as int,
        iterations: json['t'] as int,
      );
    } catch (e) {
      appLogger.w('PlexPinProofStore: stored value unreadable (${e.runtimeType})');
      return null;
    }
  }

  Future<bool> _matches(_Proof proof, String homeUserUuid, String pin) async {
    final hash = await _derive(homeUserUuid, pin, salt: proof.salt, memory: proof.memory, iterations: proof.iterations);
    if (hash.length != proof.hash.length) return false;
    var difference = 0;
    for (var i = 0; i < hash.length; i++) {
      difference |= hash[i] ^ proof.hash[i];
    }
    return difference == 0;
  }

  /// The user is part of the input, so a value moved to another user's row
  /// does not open that user's profile.
  ///
  /// In an isolate of its own, because it takes long enough to drop frames.
  /// Not the package's isolates: those give up at a fixed deadline, which a
  /// slow device can miss.
  static Future<List<int>> _derive(
    String homeUserUuid,
    String pin, {
    required List<int> salt,
    required int memory,
    required int iterations,
  }) async {
    Future<List<int>> derive() async {
      final algorithm = DartArgon2id(
        parallelism: 1,
        memory: memory,
        iterations: iterations,
        hashLength: 32,
        maxIsolates: 0,
      );
      final key = await algorithm.deriveKey(
        secretKey: SecretKey(utf8.encode(pin)),
        nonce: salt,
        associatedData: utf8.encode(homeUserUuid),
      );
      return key.extractBytes();
    }

    try {
      return await Isolate.run(derive);
    } on StateError {
      // iOS can take the isolates of a suspended app away.
      return derive();
    }
  }
}

typedef _Proof = ({List<int> salt, List<int> hash, int memory, int iterations});
