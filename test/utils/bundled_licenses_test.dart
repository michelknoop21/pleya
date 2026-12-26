import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/utils/bundled_licenses.dart';

/// Every bundled font, with the copyright line from its own name table.
const _fonts = {
  'assets/fonts/ArchivoBlack-Regular.ttf': 'Copyright 2017 The Archivo Black Project Authors',
  'assets/fonts/Inter-Bold.otf': 'Copyright 2016 The Inter Project Authors',
  'assets/fonts/Inter-Medium.otf': 'Copyright 2016 The Inter Project Authors',
  'assets/fonts/Inter-Regular.otf': 'Copyright 2016 The Inter Project Authors',
  'assets/go-noto-current-regular.ttf': 'Copyright 2022 The Noto Project Authors',
};

/// Without any whitespace: the shaders wrap and space the same text differently.
String _flat(String text) => text.replaceAll(RegExp(r'\s+'), '');

/// The licence comment a shader starts with, from its copyright or public
/// domain line to its last standard sentence. Null when there is none.
String? _shaderLicense(File file) {
  final lines = file.readAsStringSync().split('//!').first.split('\n');
  final header = _flat(lines.map((l) => l.replaceFirst(RegExp(r'^//'), '')).join());
  return RegExp(r'(Copyright\(c\)|Thisisfreeandunencumbered).*(DEALINGSINTHESOFTWARE\.)').firstMatch(header)?.group(0);
}

Iterable<File> _assets(String extensions) => Directory(
  'assets',
).listSync(recursive: true).whereType<File>().where((f) => RegExp('\\.($extensions)\$').hasMatch(f.path));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<String> texts;

  setUpAll(() async {
    LicenseRegistry.reset();
    registerBundledLicenses();
    texts = [await for (final entry in LicenseRegistry.licenses) _flat(entry.paragraphs.map((p) => p.text).join('\n'))];
  });

  tearDownAll(LicenseRegistry.reset);

  test('every bundled font has its copyright and the full OFL in the registry', () {
    expect(_assets('ttf|otf|woff2?').map((f) => f.path.replaceAll(r'\', '/')).toSet(), _fonts.keys.toSet());

    for (final MapEntry(key: path, value: copyright) in _fonts.entries) {
      // Name table strings are UTF-16BE: drop the zero bytes to read them.
      final ascii = String.fromCharCodes(File(path).readAsBytesSync().where((b) => b != 0));
      expect(ascii, contains(copyright), reason: path);
      final text = texts.where((t) => t.contains(_flat(copyright))).singleOrNull;
      expect(text, isNotNull, reason: '$path: no licence entry');
      expect(text, contains('SILOPENFONTLICENSEVersion1.1'), reason: path);
      expect(text, endsWith('OTHERDEALINGSINTHEFONTSOFTWARE.'), reason: path);
    }
  });

  test('the licence header of every bundled shader is in the registry', () {
    final shaders = _assets('glsl|hook').toList();
    expect(shaders, isNotEmpty);

    for (final shader in shaders) {
      final license = _shaderLicense(shader);
      expect(license, isNotNull, reason: '${shader.path} has no licence header');
      expect(texts.any((t) => t.contains(license!)), isTrue, reason: '${shader.path}: header not in the registry');
    }
  });
}
