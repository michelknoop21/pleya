import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/screens/settings/about_screen.dart';

void main() {
  const repo = 'https://github.com/michelknoop21/pleya';

  test('the source link points at the commit of the build', () {
    expect(AboutScreen.sourceUrlFor(repo, 'abc1234'), '$repo/tree/abc1234');
    expect(AboutScreen.sourceUrlFor('$repo.git', 'abc1234'), '$repo/tree/abc1234');
    expect(AboutScreen.sourceUrlFor('$repo/', 'a' * 40), '$repo/tree/${'a' * 40}');
  });

  test('the link in the app uses the commit that the release lanes pass', () {
    // The define is only there in a release build, so this reads the code.
    final code = File('lib/screens/settings/about_screen.dart').readAsStringSync();
    expect(code, contains("sourceUrl = sourceUrlFor(sourceRepoUrl, const String.fromEnvironment('GIT_COMMIT'))"));
  });

  test('without a usable commit or on another host it stays the repository', () {
    expect(AboutScreen.sourceUrlFor(repo, ''), repo);
    expect(AboutScreen.sourceUrlFor(repo, 'local'), repo);
    expect(AboutScreen.sourceUrlFor('https://example.org/pleya', 'abc1234'), 'https://example.org/pleya');
  });
}
