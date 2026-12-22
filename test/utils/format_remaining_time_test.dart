import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/i18n/strings.g.dart';
import 'package:pleya/utils/formatters.dart';

void main() {
  const minute = 60 * 1000;

  test('the remaining time spaces the minutes unit off the number', () {
    expect(formatRemainingTime(48 * minute, 30 * minute), contains('18 min'));
    expect(formatRemainingTime(180 * minute, 70 * minute), contains('1h 50 min'));
    expect(formatRemainingTime(100 * minute, 40 * minute), contains('1h'));
  });

  test('nothing to resume gives null', () {
    expect(formatRemainingTime(null, 5 * minute), isNull);
    expect(formatRemainingTime(48 * minute, 0), isNull);
    expect(formatRemainingTime(48 * minute, 48 * minute), isNull);
  });

  group('on the play button of a detail page', () {
    tearDown(() => LocaleSettings.setLocale(AppLocale.en));

    test('Dutch spaces the hour like the minutes', () async {
      await LocaleSettings.setLocale(AppLocale.nl);
      expect(formatPlayButtonTimeLeft(166 * minute, 65 * minute), 'nog 1 u 41 min');
      expect(formatPlayButtonTimeLeft(50 * minute, 33 * minute), 'nog 17 min');
    });

    test('nothing to say without a position, a duration or time left', () {
      expect(formatPlayButtonTimeLeft(null, 5 * minute), isNull);
      expect(formatPlayButtonTimeLeft(48 * minute, null), isNull);
      expect(formatPlayButtonTimeLeft(48 * minute, 48 * minute), isNull);
    });
  });
}
