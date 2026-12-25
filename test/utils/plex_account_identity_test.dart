import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/utils/plex_account_identity.dart';

void main() {
  String? name(Object? username) =>
      PlexAccountIdentity.fromUserInfo({'username': username, 'email': null, 'uuid': 'u'})?.name;

  group('the name', () {
    test('an ordinary one is untouched, in any script', () {
      for (final ordinary in ['Sanne', 'Zoë de Vries', '田中さん', 'محمد', 'नमस्ते', 'dvd_fan-99', 'Ева 🎬']) {
        expect(name(ordinary), ordinary);
      }
    });

    test('is one line without anything invisible', () {
      expect(name('  Sanne\n\n\tde   Vries \r'), 'Sanne de Vries');
      expect(name('San\u200bne\u202egpj.exe\u2069'), 'Sannegpj.exe');
      expect(name('a \u200b b'), 'a b');
      expect(name('\u0000\u001b[31mSanne'), '[31mSanne');
      expect(name('a${'\u0301' * 300}b'), 'a\u0301\u0301b');
    });

    test('is at most $_max characters long', () {
      final long = name('W' * 5000)!;
      expect(long.runes.length, _max);
      expect(long, endsWith('…'));
      expect(name('🎬' * 100)!.runes.length, _max);
      expect(name('W' * _max), 'W' * _max);
    });

    test('nothing left of it: no identity at all', () {
      for (final empty in [
        null,
        '',
        '   ',
        '\u200b\u202e',
        '\u3164\uffa0',
        '\u034f',
        '\ufe0f\u180b',
        '\u17b4',
        '\u0301',
        7,
        <String>[],
      ]) {
        expect(name(empty), isNull, reason: '$empty');
      }
    });

    test('an email address used as a name is masked, wherever it stands', () {
      for (final address in [
        'sanne@example.com',
        'sanne＠example.com',
        'sanne @ example.com',
        'ik ben sanne@example.com hoi',
        'sanne\u200b@example.com',
      ]) {
        final shown = name(address)!;
        expect(shown, contains('s•••@e•••.com'), reason: address);
        expect(shown, isNot(contains('anne')), reason: address);
        expect(shown, isNot(contains('xample')), reason: address);
      }
    });
  });

  group('the second mark', () {
    test('masks the address beside the name', () {
      final identity = PlexAccountIdentity.fromUserInfo({
        'username': 'Sanne',
        'email': 'sanne@mail.example.co.uk',
        'uuid': ' u ',
      })!;
      expect(identity.name, 'Sanne');
      expect(identity.maskedEmail, 's•••@m•••.uk');
      expect(identity.uuid, 'u');
    });

    test('is not repeated when it already is the name', () {
      for (final username in [null, '', 'sanne@example.com']) {
        final identity = PlexAccountIdentity.fromUserInfo({'username': username, 'email': 'sanne@example.com'})!;
        expect(identity.name, 's•••@e•••.com');
        expect(identity.maskedEmail, isNull);
        expect(identity.uuid, isNull);
      }
    });

    test('never shows more than the first letters and the top-level domain', () {
      expect(PlexAccountIdentity.maskEmail('a@b.nl'), 'a•••@b•••.nl');
      expect(PlexAccountIdentity.maskEmail('\u202ea@🎬.x'), '•••@•••');
      expect(PlexAccountIdentity.maskEmail('sanne@localhost'), 's•••@l•••');
      for (final other in [null, '', 'sanne', '@', 'a@', '@b.nl', ' @ ', 'a@b@c.nl', 'a@${'b' * 600}.nl']) {
        expect(PlexAccountIdentity.maskEmail(other), isNull, reason: '$other');
      }
    });
  });
}

const _max = PlexAccountIdentity.maxNameLength;
