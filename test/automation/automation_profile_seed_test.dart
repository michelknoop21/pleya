import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/automation/automation_profile_seed.dart';
import 'package:pleya/profiles/profile_connection.dart';

void main() {
  test('the seeded profile borrows every row, so it never carries the lender\'s rights', () {
    final acquired = DateTime(2026, 12, 1);
    final now = DateTime(2026, 12, 22);
    final lender = [
      ProfileConnection(
        profileId: 'owner',
        connectionId: 'pleya-server',
        userIdentifier: 'u1',
        tokenAcquiredAt: acquired,
      ),
      ProfileConnection(profileId: 'owner', connectionId: 'jellyfin', userIdentifier: 'u2', tokenAcquiredAt: acquired),
    ];

    final rows = seededBorrowRows(lender, profileId: 'kind', now: now);

    expect(rows.map((r) => r.connectionId), ['pleya-server', 'jellyfin']);
    expect(rows.every((r) => r.profileId == 'kind'), isTrue);
    expect(rows.every((r) => r.borrowed), isTrue);
    expect(rows.every((r) => r.tokenAcquiredAt == now), isTrue);
    expect(lender.every((r) => !r.borrowed), isTrue, reason: 'the lender keeps its own rows');
  });
}
