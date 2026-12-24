import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  // Android 11+ hides other apps from resolveActivity unless the manifest
  // declares the query, and then MainActivity reports voice search as missing.
  test('the manifest declares the speech recognizer MainActivity asks for', () {
    final activity = File('android/app/src/main/kotlin/nl/michelknoop/pleya/MainActivity.kt').readAsStringSync();
    expect(activity, contains('Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)'));
    expect(activity, contains('resolveActivity(packageManager)'));

    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    final queries = RegExp(r'<queries>(.*?)</queries>', dotAll: true).firstMatch(manifest)!.group(1)!;
    // The value of RecognizerIntent.ACTION_RECOGNIZE_SPEECH.
    expect(
      queries,
      matches(RegExp(r'<intent>\s*<action android:name="android\.speech\.action\.RECOGNIZE_SPEECH"\s*/>\s*</intent>')),
    );
  });
}
