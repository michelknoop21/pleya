import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/connection/connection.dart';
import 'package:pleya/connection/connection_registry.dart';
import 'package:pleya/database/app_database.dart';
import 'package:pleya/models/plex/plex_home_user.dart';
import 'package:pleya/profiles/plex_pin_proof_store.dart';
import 'package:pleya/profiles/profile_connection_registry.dart';
import 'package:pleya/services/credential_vault.dart';
import 'package:pleya/services/reconnect_backoff.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test_helpers/prefs.dart';

const _account = 'plex-1';
const _anna = 'u-anna';

PlexHomeUser _user(String uuid, {required bool protected}) =>
    PlexHomeUser.fromJson({'id': 1, 'uuid': uuid, 'title': uuid, 'protected': protected});

void main() {
  late AppDatabase db;
  late ConnectionRegistry connections;
  late DateTime now;
  late PlexPinProofStore store;

  PlexAccountConnection account({String token = 'account-token'}) => PlexAccountConnection(
    id: _account,
    accountToken: token,
    clientIdentifier: 'client',
    accountLabel: 'Plex',
    createdAt: DateTime(2026),
  );

  setUp(() async {
    resetSharedPreferencesForTest();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    connections = ConnectionRegistry(db);
    now = DateTime(2026, 12, 25, 12);
    store = PlexPinProofStore(db, attempts: ReconnectBackoff(now: () => now));
    await connections.upsert(account());
  });

  tearDown(() => db.close());

  Future<String> raw() async => (await db.select(db.plexPinProofs).get()).single.proof;

  test('a PIN Plex accepted is recognised, another is not', () async {
    expect(await store.state(_account, _anna), PlexPinProofState.none);
    expect(await store.check(_account, _anna, '1234'), PlexPinCheck.unavailable);
    await store.accepted(_account, _anna, '1234');
    expect(await store.state(_account, _anna), PlexPinProofState.usable);
    expect(await store.check(_account, _anna, '1234'), PlexPinCheck.match);
    expect(await store.check(_account, _anna, '4321'), PlexPinCheck.mismatch);
  });

  test('the value is encrypted, salted per entry, and in the database only', () async {
    await store.accepted(_account, _anna, '1234');
    final first = await raw();
    await store.accepted(_account, _anna, '1234');
    expect(await raw(), isNot(first));
    expect(CredentialVault.isProtected(first), isTrue);
    expect(first, isNot(contains('1234')));

    final revealed = await CredentialVault.reveal(first);
    final again = await CredentialVault.reveal(await raw());
    expect(revealed, isNot(again), reason: 'the salt under the encryption differs too');

    final prefs = await SharedPreferences.getInstance();
    for (final key in prefs.getKeys()) {
      expect('${prefs.get(key)}', isNot(contains(first)));
      expect('${prefs.get(key)}', isNot(contains(revealed)));
    }
  });

  test('a value moved to another user does not open that user', () async {
    await store.accepted(_account, _anna, '1234');
    await db.customStatement("UPDATE plex_pin_proofs SET home_user_uuid = 'u-bob'");
    expect(await store.check(_account, 'u-bob', '1234'), PlexPinCheck.mismatch);
  });

  test('a new PIN replaces the old one', () async {
    await store.accepted(_account, _anna, '1234');
    await store.accepted(_account, _anna, '5678');
    expect(await store.check(_account, _anna, '1234'), PlexPinCheck.mismatch);
    expect(await store.check(_account, _anna, '5678'), PlexPinCheck.match);
  });

  test('Plex refusing the PIN on file closes it; refusing another PIN changes nothing', () async {
    await store.accepted(_account, _anna, '1234');
    await store.refused(_account, _anna, '0000');
    expect(await store.state(_account, _anna), PlexPinProofState.usable);

    await store.refused(_account, _anna, '1234');
    expect(await raw(), isEmpty);
    // Not `none`: a profile that has a PIN never falls back to opening without.
    expect(await store.state(_account, _anna), PlexPinProofState.closed);
    expect(await store.check(_account, _anna, '1234'), PlexPinCheck.unavailable);

    await store.accepted(_account, _anna, '5678');
    expect(await store.state(_account, _anna), PlexPinProofState.usable);
  });

  test('a value that is not from this vault is closed, not absent', () async {
    await store.accepted(_account, _anna, '1234');
    await db.customStatement("UPDATE plex_pin_proofs SET proof = 'plain text'");
    expect(await store.state(_account, _anna), PlexPinProofState.closed);
  });

  test('a readable value that did not come out of the vault is not used', () async {
    await store.accepted(_account, _anna, '1234');
    final readable = await CredentialVault.reveal(await raw());
    await db.update(db.plexPinProofs).write(PlexPinProofsCompanion(proof: Value(readable)));
    expect(await store.state(_account, _anna), PlexPinProofState.closed);
    expect(await store.check(_account, _anna, '1234'), PlexPinCheck.unavailable);
  });

  test('wrong entries wait, and the right PIN waits with them', () async {
    await store.accepted(_account, _anna, '1234');
    expect(await store.check(_account, _anna, '0001'), PlexPinCheck.mismatch);
    expect(await store.check(_account, _anna, '0002'), PlexPinCheck.mismatch);
    expect(await store.check(_account, _anna, '1234'), PlexPinCheck.wait);
    expect(store.waitLeft(_account, _anna), const Duration(seconds: 10));

    now = now.add(const Duration(seconds: 11));
    expect(await store.check(_account, _anna, '0003'), PlexPinCheck.mismatch);
    expect(store.waitLeft(_account, _anna), const Duration(seconds: 20));

    now = now.add(const Duration(seconds: 21));
    expect(await store.check(_account, _anna, '1234'), PlexPinCheck.match);
    expect(store.waitLeft(_account, _anna), isNull);
  });

  test('a fresh Home list drops who left and who has no PIN any more', () async {
    for (final uuid in ['stays', 'no-pin', 'left']) {
      await store.accepted(_account, uuid, '1234');
    }
    await store.reconcile(_account, const []);
    expect(await db.select(db.plexPinProofs).get(), hasLength(3), reason: 'an empty answer says nothing');

    await store.reconcile(_account, [_user('stays', protected: true), _user('no-pin', protected: false)]);
    expect((await db.select(db.plexPinProofs).get()).map((r) => r.homeUserUuid), ['stays']);
  });

  test('signing the account out removes the values, refreshing its token does not', () async {
    await store.accepted(_account, _anna, '1234');
    await connections.upsert(account(token: 'rotated'));
    expect(await store.state(_account, _anna), PlexPinProofState.usable);

    await connections.remove(_account);
    expect(await db.select(db.plexPinProofs).get(), isEmpty);
  });

  test('logging out clears everything', () async {
    final registry = ProfileConnectionRegistry(db);
    await registry.plexPinProofs.accepted(_account, _anna, '1234');
    await registry.clear();
    expect(await db.select(db.plexPinProofs).get(), isEmpty);
  });
}
