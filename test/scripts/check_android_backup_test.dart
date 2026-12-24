@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// CI draait dezelfde controle op de samengevoegde manifesten van de debug- en
/// de releasevariant; hier het bronmanifest en de regels zelf, plus varianten
/// die de controle moet afkeuren.
const _manifest = 'android/app/src/main/AndroidManifest.xml';
const _res = 'android/app/src/main/res';
const _rules = '$_res/xml/data_extraction_rules.xml';

void main() {
  late Directory tmp;

  setUp(() => tmp = Directory.systemTemp.createTempSync('android_backup_'));
  tearDown(() => tmp.deleteSync(recursive: true));

  ProcessResult check(String manifest, String res) => Process.runSync(
    'python3',
    ['scripts/check_android_backup.py', manifest],
    environment: {'PLEYA_ANDROID_RES': res},
  );

  /// Draait de controle op een kopie waarin [from] door [to] vervangen is.
  ProcessResult checkChanged({String file = _rules, required Pattern from, required String to}) {
    String copy(String source, String target) {
      final before = File(source).readAsStringSync();
      final after = source == file ? before.replaceFirst(from, to) : before;
      if (source == file) expect(after, isNot(before), reason: 'de vervanging raakt niets');
      File(target)
        ..createSync(recursive: true)
        ..writeAsStringSync(after);
      return target;
    }

    copy(_rules, p.join(tmp.path, 'xml', 'data_extraction_rules.xml'));
    return check(copy(_manifest, p.join(tmp.path, 'AndroidManifest.xml')), tmp.path);
  }

  test('nothing the app stores goes into an Android backup or device transfer', () {
    final result = check(_manifest, _res);
    expect(result.exitCode, 0, reason: '${result.stdout}${result.stderr}');
  });

  test('backup switched on is refused', () {
    final result = checkChanged(file: _manifest, from: 'allowBackup="false"', to: 'allowBackup="true"');
    expect(result.exitCode, 1);
    expect(result.stdout, contains('allowBackup is true'));
  });

  test('a manifest without transfer rules is refused', () {
    final result = checkChanged(file: _manifest, from: RegExp(r'android:dataExtractionRules="[^"]*"'), to: '');
    expect(result.exitCode, 1);
    expect(result.stdout, contains('dataExtractionRules is niet gezet'));
  });

  test('rules without a device-transfer section are refused', () {
    final result = checkChanged(from: RegExp(r'<device-transfer>.*</device-transfer>', dotAll: true), to: '');
    expect(result.exitCode, 1);
    expect(result.stdout, contains('<device-transfer> staat er 0 keer in'));
  });

  test('one storage location left out is refused', () {
    final result = checkChanged(from: '<exclude domain="file" path="." />', to: '');
    expect(result.exitCode, 1);
    expect(result.stdout, contains('<cloud-backup> sluit niet uit: file'));
  });

  test('an include is refused', () {
    final result = checkChanged(
      from: '<device-transfer>',
      to: '<device-transfer><include domain="sharedpref" path="." />',
    );
    expect(result.exitCode, 1);
    expect(result.stdout, contains('<device-transfer> bevat een <include>'));
  });
}
