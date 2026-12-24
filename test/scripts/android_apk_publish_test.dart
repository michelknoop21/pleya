/// A-27, AN-9: scripts/android_apk_publish.sh against folders that look like
/// the NAS. Small text files stand in for the APKs, a stub for aapt2.
///
/// The one rule: if the version file exists, it describes pleya-latest.apk.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/services/android_update_check.dart';

void main() {
  final script = File('scripts/android_apk_publish.sh').absolute.path;
  late Directory sandbox;
  late Directory downloads;
  late Directory inbox;
  late Directory folder;

  File inFolder(String name) => File('${folder.path}/$name');
  File live() => File('${downloads.path}/android-version.json');
  File latest() => inFolder('pleya-latest.apk');

  setUp(() {
    sandbox = Directory.systemTemp.createTempSync('apk-publish');
    downloads = Directory('${sandbox.path}/downloads')..createSync();
    inbox = Directory('${sandbox.path}/inbox')..createSync();
    folder = Directory('${downloads.path}/geheime-map')..createSync();
    latest().writeAsStringSync('oude apk');
  });
  tearDown(() => sandbox.deleteSync(recursive: true));

  /// As on the NAS: `sh -s -- command < script`. [path] goes before PATH.
  Future<({int code, String output})> run(List<String> arguments, {String? path, String? androidHome}) async {
    final process = await Process.start(
      'sh',
      ['-s', '--', ...arguments],
      environment: {
        'PLEYA_DOWNLOADS': downloads.path,
        'PLEYA_INBOX': inbox.path,
        'ANDROID_HOME': ?androidHome,
        if (path != null) 'PATH': '$path:${Platform.environment['PATH']}',
      },
    );
    final output = StringBuffer();
    final streams = [
      process.stdout.transform(utf8.decoder).forEach(output.write),
      process.stderr.transform(utf8.decoder).forEach(output.write),
    ];
    process.stdin.add(File(script).readAsBytesSync());
    await process.stdin.close().catchError((_) {});
    final code = await process.exitCode;
    await Future.wait(streams);
    expect('$output', isNot(contains('geheime-map')), reason: 'the folder never shows up in a log');
    return (code: code, output: '$output');
  }

  Future<void> ok(List<String> arguments) async {
    final result = await run(arguments);
    expect(result.code, 0, reason: result.output);
  }

  Future<void> refused(List<String> arguments, String why) async {
    final result = await run(arguments);
    expect(result.code, isNot(0), reason: result.output);
    expect(result.output, contains(why));
  }

  /// An SDK whose aapt2 reports whatever the test wants.
  String sdk({String id = 'nl.michelknoop.pleya', String code = '471', String name = '2.8.1'}) {
    final home = Directory('${sandbox.path}/sdk')..createSync();
    File('${home.path}/build-tools/36.0.0/aapt2')
      ..createSync(recursive: true)
      ..writeAsStringSync(
        '#!/bin/sh\necho "package: name=\'$id\' versionCode=\'$code\' versionName=\'$name\' platformBuildVersionName=\'16\'"\n'
        "echo \"sdkVersion:'25'\"\n",
      );
    Process.runSync('chmod', ['+x', '${home.path}/build-tools/36.0.0/aapt2']);
    Directory('${home.path}/build-tools/9.leeg').createSync();
    return home.path;
  }

  Future<void> upload(int code, {String content = 'nieuwe apk'}) async {
    final apk = File('${sandbox.path}/app-release.apk')..writeAsStringSync('$content $code');
    final result = await run(['voorbereiden', apk.path, inbox.path], androidHome: sdk(code: '$code'));
    expect(result.code, 0, reason: result.output);
  }

  Future<void> publish(int code) async {
    await upload(code);
    await ok(['klaarzetten', '$code']);
    await ok(['openzetten', '$code']);
  }

  /// The rule, checked the way the app and a downloader would see it.
  void expectConsistent() {
    if (!live().existsSync()) return;
    final data = jsonDecode(live().readAsStringSync()) as Map<String, dynamic>;
    expect(latest().readAsStringSync(), 'nieuwe apk ${data['versionCode']}');
    expect(data['size'], latest().lengthSync());
  }

  int? announced() => live().existsSync() ? AndroidUpdateCheck.parse(live().readAsBytesSync()).versionCode : null;

  test('a candidate is next to the current APK and announced nowhere', () async {
    await upload(471);
    expect(live().existsSync(), isFalse);
    await ok(['klaarzetten', '471']);
    expect(latest().readAsStringSync(), 'oude apk');
    expect(inFolder('pleya-kandidaat-471.apk').readAsStringSync(), 'nieuwe apk 471');
    expect(live().existsSync(), isFalse);
    expect(inbox.listSync(), isEmpty);
  });

  test('a candidate leaves the notice for the current version alone', () async {
    await publish(471);
    final before = live().readAsStringSync();
    await upload(472);
    await ok(['klaarzetten', '472']);
    expect(live().readAsStringSync(), before);
    await ok(['controleer']);
    expectConsistent();
  });

  test('opening up swaps the APK and writes a file the app accepts', () async {
    await publish(471);
    final release = AndroidUpdateCheck.parse(live().readAsBytesSync());
    expect(release.versionCode, 471);
    expect(release.versionName, '2.8.1');
    expect(DateTime.now().difference(release.published).inMinutes, 0);
    expect(inFolder('pleya-vorige.apk').readAsStringSync(), 'oude apk');
    expect(inFolder('pleya-kandidaat-471.apk').existsSync(), isFalse);
    expect(live().statSync().modeString(), 'rw-r--r--');
    expect(latest().statSync().modeString(), 'rw-r--r--');
    expectConsistent();
    await ok(['controleer']);
  });

  // Every external command the swap uses fails in turn, before and after it
  // did its work, as a broken connection would. Whatever is left must be
  // either consistent or without a version file, and a second run finishes.
  for (final command in ['cp', 'ln', 'rm', 'mv', 'chmod', 'date']) {
    for (final after in [false, true]) {
      test('stopping ${after ? 'after' : 'at'} each $command never leaves the two apart', () async {
        await publish(471);
        final bin = Directory('${sandbox.path}/bin')..createSync();
        final real = (Process.runSync('sh', ['-c', 'command -v $command']).stdout as String).trim();
        final counter = File('${sandbox.path}/teller');
        var code = 471;
        for (var nth = 1; nth <= 4; nth++) {
          code++;
          await upload(code);
          await ok(['klaarzetten', '$code']);
          counter.writeAsStringSync('');
          File('${bin.path}/$command').writeAsStringSync(
            '#!/bin/sh\nprintf x >>"${counter.path}"\n'
            'if [ "\$(wc -c <"${counter.path}" | tr -d " ")" -eq $nth ]; then ${after ? '$real "\$@"; ' : ''}kill -9 \$PPID; exit 1; fi\n'
            'exec $real "\$@"\n',
          );
          Process.runSync('chmod', ['+x', '${bin.path}/$command']);
          final result = await run(['openzetten', '$code'], path: bin.path);
          if (nth == 1) expect(result.code, isNot(0), reason: '$command was reached');
          expectConsistent();
          expect(latest().existsSync(), isTrue);
          if (result.code != 0) await ok(['openzetten', '$code']);
          expect(announced(), code);
          expectConsistent();
        }
      });
    }
  }

  test('going back hands out the previous APK, with its own version file', () async {
    await publish(471);
    await publish(472);
    await ok(['terugzetten']);
    expect(announced(), 471);
    expect(inFolder('pleya-teruggetrokken.apk').readAsStringSync(), 'nieuwe apk 472');
    expectConsistent();
  });

  test('going back to an APK without a version file announces nothing', () async {
    await publish(471);
    await ok(['terugzetten']);
    expect(latest().readAsStringSync(), 'oude apk');
    expect(live().existsSync(), isFalse);
  });

  group('refuses', () {
    test('a number that is not higher', () async {
      await publish(471);
      await upload(471);
      await ok(['klaarzetten', '471']);
      await refused(['openzetten', '471'], 'hoger nummer');
      await upload(470);
      await ok(['klaarzetten', '470']);
      await refused(['openzetten', '470'], 'hoger nummer');
      expect(announced(), 471);
      expectConsistent();
    });

    test('an upload that arrived damaged', () async {
      await upload(471);
      File('${inbox.path}/pleya-kandidaat-471.apk').writeAsStringSync('nieuwe');
      await refused(['klaarzetten', '471'], 'niet het bestand');
      expect(inFolder('pleya-kandidaat-471.apk').existsSync(), isFalse);
    });

    test('a candidate that was changed on the NAS, before touching anything', () async {
      await publish(471);
      await upload(472);
      await ok(['klaarzetten', '472']);
      inFolder('pleya-kandidaat-472.apk').writeAsStringSync('nieuwe apk 999');
      await refused(['openzetten', '472'], 'niet het bestand');
      expect(announced(), 471);
      expectConsistent();
    });

    test('a candidate that was never staged, and a number that is none', () async {
      await refused(['openzetten', '471'], 'ontbreekt');
      await refused(['openzetten', '../471'], 'buildnummer');
      await refused(['openzetten'], 'buildnummer');
      await refused(['weg'], 'onbekende opdracht');
      expect(latest().readAsStringSync(), 'oude apk');
    });

    test('no current APK, or two', () async {
      latest().deleteSync();
      await refused(['controleer'], 'geen pleya-latest.apk');
      latest().writeAsStringSync('oude apk');
      File('${downloads.path}/kopie/pleya-latest.apk').createSync(recursive: true);
      await refused(['controleer'], 'meer dan een');
    });

    test('another app, a build number or a name the app would not read', () async {
      final apk = File('${sandbox.path}/app.apk')..writeAsStringSync('x');
      for (final home in [
        () => sdk(id: 'nl.michelknoop.pleya.verify'),
        () => sdk(code: ''),
        () => sdk(name: '2.8.1-beta'),
      ]) {
        final result = await run(['voorbereiden', apk.path, inbox.path], androidHome: home());
        expect(result.code, isNot(0), reason: result.output);
      }
      expect(inbox.listSync(), isEmpty);
    });
  });

  test('controleer notices an APK that was swapped by hand', () async {
    await publish(471);
    latest().writeAsStringSync('iets anders');
    await refused(['controleer'], 'niet de APK die er staat');
  });
}
