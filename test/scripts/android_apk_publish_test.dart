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
  late Directory archive;

  File inFolder(String name) => File('${folder.path}/$name');
  File live() => File('${downloads.path}/android-version.json');
  File inArchive(String name) => File('${archive.path}/$name');
  File latest() => inFolder('pleya-latest.apk');

  setUp(() {
    sandbox = Directory.systemTemp.createTempSync('apk-publish');
    downloads = Directory('${sandbox.path}/downloads')..createSync();
    inbox = Directory('${sandbox.path}/inbox')..createSync();
    archive = Directory('${sandbox.path}/archief');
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
        'PLEYA_ARCHIVE': archive.path,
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

  Future<void> stage(int code, {String content = 'nieuwe apk'}) async {
    await upload(code, content: content);
    await ok(['klaarzetten', '$code']);
  }

  /// The APK that was there before the script is 470; only the first run is told.
  Future<void> publish(int code) async {
    await stage(code);
    await ok([
      'openzetten',
      '$code',
      if (!archive.existsSync() || archive.listSync().every((f) => f.path.contains('bezig'))) ...['--huidig', '470'],
    ]);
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
    expect(inArchive('pleya-470.apk').readAsStringSync(), 'oude apk');
    expect(folder.listSync(), hasLength(1), reason: 'old APKs are not on the site');
    expect(inFolder('pleya-kandidaat-471.apk').existsSync(), isFalse);
    expect(live().statSync().modeString(), 'rw-r--r--');
    expect(latest().statSync().modeString(), 'rw-r--r--');
    expectConsistent();
    await ok(['controleer']);
  });

  // Every external command the swap uses fails in turn, before and after it
  // did its work, as a broken connection would. Whatever is left must be
  // either consistent or without a version file, and a second run finishes.
  for (final command in ['cp', 'rm', 'mv', 'chmod', 'date']) {
    for (final after in [false, true]) {
      test('stopping ${after ? 'after' : 'at'} each $command never leaves the two apart', () async {
        await publish(471);
        final bin = Directory('${sandbox.path}/bin')..createSync();
        final real = (Process.runSync('sh', ['-c', 'command -v $command']).stdout as String).trim();
        final counter = File('${sandbox.path}/teller');
        var code = 471;
        for (var nth = 1; nth <= 9; nth++) {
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
          expect(inArchive('pleya-470.apk').readAsStringSync(), 'oude apk');
          expect(inArchive('pleya-${code - 1}.apk').readAsStringSync(), 'nieuwe apk ${code - 1}');
          if (result.code != 0) await ok(['openzetten', '$code']);
          expect(announced(), code);
          expectConsistent();
        }
      });
    }
  }

  test('an interrupted going back is finished by the same command', () async {
    await publish(471);
    await publish(472);
    final bin = Directory('${sandbox.path}/bin')..createSync();
    final real = (Process.runSync('sh', ['-c', 'command -v mv']).stdout as String).trim();
    final stub = File('${bin.path}/mv');
    var stopped = 0;
    for (var nth = 1; nth <= 4; nth++) {
      final counter = File('${sandbox.path}/teller')..writeAsStringSync('');
      stub.writeAsStringSync(
        '#!/bin/sh\nprintf x >>"${counter.path}"\n$real "\$@"\n'
        '[ "\$(wc -c <"${counter.path}" | tr -d " ")" -ne $nth ] || kill -9 \$PPID\n',
      );
      Process.runSync('chmod', ['+x', stub.path]);
      final result = await run(['terugzetten', nth.isOdd ? '471' : '472'], path: bin.path);
      expectConsistent();
      if (result.code != 0) stopped++;
      await ok(['terugzetten', nth.isOdd ? '471' : '472']);
      expect(announced(), nth.isOdd ? 471 : 472);
    }
    expect(stopped, greaterThanOrEqualTo(2));
  });

  group('the way back', () {
    test('two bad releases in a row leave the last good one within reach', () async {
      await publish(471);
      await publish(472);
      await ok(['terugzetten', '471']);
      expect(announced(), 471);
      expectConsistent();
      await ok(['terugzetten', '470']);
      expect(latest().readAsStringSync(), 'oude apk');
      expect(live().existsSync(), isFalse, reason: 'its version name is not known');
      await ok(['terugzetten', '472']);
      expect(announced(), 472);
      expectConsistent();
    });

    test('interrupted, damaged and uploaded again, every old APK is still there', () async {
      await publish(471);
      // The swap was done, the version file was not, and the APK went bad.
      live().deleteSync();
      latest().writeAsStringSync('nieuwe apk 4');
      await stage(471);
      await ok(['openzetten', '471']);
      expect(announced(), 471);
      expectConsistent();
      expect(inArchive('pleya-470.apk').readAsStringSync(), 'oude apk');
      expect(inArchive('pleya-471.apk').readAsStringSync(), 'nieuwe apk 471');
      expect(
        archive.listSync().whereType<File>().where((f) => f.path.contains('onbekend')).single.readAsStringSync(),
        'nieuwe apk 4',
      );
      await ok(['terugzetten', '470']);
      expect(latest().readAsStringSync(), 'oude apk');
    });

    test('runs at the same time never lose an APK', () async {
      await publish(471);
      for (var code = 472; code < 492; code += 2) {
        await stage(code);
        await stage(code + 1);
        await Future.wait([
          run(['openzetten', '$code']),
          run(['openzetten', '${code + 1}']),
          run(['terugzetten', '470']),
        ]);
        expect(inArchive('pleya-470.apk').readAsStringSync(), 'oude apk');
        expect(inArchive('pleya-471.apk').readAsStringSync(), 'nieuwe apk 471');
        if (live().existsSync()) expectConsistent();
        await stage(code + 1);
        await ok(['openzetten', '${code + 1}']);
        expect(announced(), code + 1);
        expectConsistent();
      }
    });

    test('a run that is busy keeps others out; the mark of a dead one does not', () async {
      await publish(471);
      await stage(472);
      final other = await Process.start('sh', ['-c', 'read wacht; :', 'sh', 'openzetten']);
      final mark = inArchive('bezig.${other.pid}')..writeAsStringSync('');
      for (final arguments in [
        ['openzetten', '472'],
        ['terugzetten', '470'],
        ['klaarzetten', '472'],
      ]) {
        await refused(arguments, 'loopt al een andere run');
      }
      expect(announced(), 471);

      other.kill(ProcessSignal.sigkill);
      await other.exitCode;
      expect(mark.existsSync(), isTrue);
      // A number that was given to something else since then. Only /proc can tell.
      if (Platform.isLinux) inArchive('bezig.$pid').writeAsStringSync('');
      await ok(['openzetten', '472']);
      expect(announced(), 472);
    });

    test('two APKs with one number are both kept', () async {
      inFolder('pleya-latest.apk').writeAsStringSync('oude apk');
      archive.createSync();
      inArchive('pleya-470.apk').writeAsStringSync('een andere 470');
      await stage(471);
      await ok(['openzetten', '471', '--huidig', '470']);
      expect(inArchive('pleya-470.apk').readAsStringSync(), 'een andere 470');
      final second = archive
          .listSync()
          .whereType<File>()
          .map((f) => f.uri.pathSegments.last)
          .firstWhere((name) => RegExp(r'^pleya-470-[0-9a-f]{12}\.apk$').hasMatch(name));
      expect(inArchive(second).readAsStringSync(), 'oude apk');
      await ok(['terugzetten', second.substring('pleya-'.length, second.length - '.apk'.length)]);
      expect(latest().readAsStringSync(), 'oude apk');
    });

    test('cleaned up: the number still counts, the APK is no longer offered', () async {
      await publish(471);
      await publish(472);
      inArchive('pleya-471.apk').deleteSync();
      await refused(['terugzetten', '471'], 'opgeruimd');
      expect(announced(), 472);
      expectConsistent();
      await refused(['terugzetten'], 'APK opgeruimd');
      await refused(['terugzetten', '400'], 'niet in het archief');
      await refused(['terugzetten', '../471'], 'geef de versie');
    });

    test('a damaged archive copy is not handed out', () async {
      await publish(471);
      await publish(472);
      inArchive('pleya-471.apk').writeAsStringSync('stuk');
      await refused(['terugzetten', '471'], 'beschadigd');
      expect(announced(), 472);
      expectConsistent();
    });
  });

  group('without a usable version file', () {
    for (final broken in [false, true]) {
      test('(${broken ? 'broken' : 'missing'}) the highest number still counts', () async {
        await publish(472);
        broken ? live().writeAsStringSync('{"versionCode": 9') : live().deleteSync();
        await stage(460);
        await refused(['openzetten', '460'], '472 is al uitgedeeld');
        expect(latest().readAsStringSync(), 'nieuwe apk 472');
        await publish(473);
        expect(announced(), 473);
        expectConsistent();
      });
    }

    test('a broken one is repaired by opening up again, or by going back', () async {
      await publish(471);
      await publish(472);
      live().writeAsStringSync('kapot');
      await ok(['openzetten', '472']);
      expect(announced(), 472);
      live().writeAsStringSync('kapot');
      await ok(['terugzetten', '471']);
      expect(announced(), 471);
      expectConsistent();
    });

    test('the very first time it asks for the current number', () async {
      await stage(471);
      await refused(['openzetten', '471'], '--huidig');
      expect(latest().readAsStringSync(), 'oude apk');
      await refused(['openzetten', '471', '--huidig', '471'], 'lager nummer');
      expect(latest().readAsStringSync(), 'oude apk');
    });

    test('and refuses a candidate below it', () async {
      await stage(471);
      await refused(['openzetten', '471', '--huidig', '2470'], 'lager nummer');
      expect(inArchive('pleya-2470.json').existsSync(), isFalse, reason: 'a typing error may not stick');
      expect(latest().readAsStringSync(), 'oude apk');
      expect(live().existsSync(), isFalse);
    });
  });

  group('refuses', () {
    test('a number that is not higher', () async {
      await publish(471);
      await stage(471, content: 'andere apk');
      await refused(['openzetten', '471'], 'andere inhoud');
      await stage(469);
      await refused(['openzetten', '469'], 'hoger nummer');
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
      await refused(['openzetten', '471', '--dwing'], 'onbekende optie');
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
