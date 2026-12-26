import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The Dutch UI showed "Search for a movie or show to request" because the key
/// only ever existed in the base locale, and slang's fallback_strategy is
/// base_locale. Nothing crashes when that happens, so only a check like this
/// catches it.
void main() {
  Map<String, dynamic> seerrSection(String locale) {
    final file = File('lib/i18n/$locale.i18n.json');
    final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    return (json['seerr'] as Map).cast<String, dynamic>();
  }

  test('every English seerr string has a Dutch counterpart', () {
    final en = seerrSection('en');
    final nl = seerrSection('nl');

    expect(en.keys.where((k) => !nl.containsKey(k)), isEmpty, reason: 'these fall back to English in the Dutch UI');
  });

  test('the blocklisted status is translated in every language', () {
    final files = Directory('lib/i18n').listSync().map((f) => f.path).where((p) => p.endsWith('.i18n.json'));
    final locales = [for (final p in files) p.split('/').last.split('.').first];
    expect(locales, hasLength(16));
    for (final locale in locales) {
      final text = seerrSection(locale)['blocklisted'];
      expect(text, isNotNull, reason: locale);
      if (locale != 'en') expect(text, isNot(seerrSection('en')['blocklisted']), reason: locale);
    }
  });

  test('the note that Trakt did not confirm a disconnect is translated in every language', () {
    final texts = {
      for (final f in Directory('lib/i18n').listSync().whereType<File>())
        if (f.path.endsWith('.i18n.json'))
          f.path: ((jsonDecode(f.readAsStringSync()) as Map)['trakt'] as Map)['disconnectUnconfirmed'],
    };
    expect(texts, hasLength(16));
    expect(texts.values, everyElement(allOf(isNotNull, contains('Trakt'), contains('Pleya'))));
    expect(texts.values.toSet(), hasLength(16));
  });

  test('the request search placeholder is actually translated', () {
    final en = seerrSection('en');
    final nl = seerrSection('nl');

    expect(nl['searchPlaceholder'], isNotNull);
    expect(nl['searchPlaceholder'], isNot(en['searchPlaceholder']));
  });

  test('no Dutch seerr string is a verbatim copy of the English one', () {
    final en = seerrSection('en');
    final nl = seerrSection('nl');

    // A handful are the same word in both languages and stay that way.
    // `railGenre` and `railStatus` joined them with DEC-108: "Genre" and
    // "Status" are the Dutch words, and inventing a difference for the sake of
    // this assertion would make the rail read worse than leaving it alone.
    const sharedWords = {'fourKBadge', 'percentMatch', 'server', 'cast', 'railGenre', 'railStatus'};
    final copies = en.keys.where((k) => !sharedWords.contains(k) && nl[k] == en[k]);

    expect(copies, isEmpty);
  });
}
