import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/utils/bundled_licenses.dart';
import 'package:pleya/utils/native_licenses.dart';

/// Swift packages by their identity in `Package.resolved`. MPVKit is a wrapper
/// around the libraries under mpv; SQLite is in the public domain.
const _swiftPackages = {
  'dkcamera': 'DKCamera',
  'dkimagepickercontroller': 'DKImagePickerController',
  'dkphotogallery': 'DKPhotoGallery',
  'mpvkit': 'mpv',
  'sdwebimage': 'SDWebImage',
  'sentry-cocoa': 'Sentry Cocoa',
  'sparkle': 'Sparkle',
  'swiftygif': 'SwiftyGif',
  'tocropviewcontroller': 'TOCropViewController',
};

Set<String> _names(NativeBuild build) => {
  for (final l in nativeLicenses)
    if (l.builds.contains(build)) l.name,
};

Future<String> _registryText(String name) async => [
  await for (final entry in LicenseRegistry.licenses)
    if (entry.packages.contains(name)) ...entry.paragraphs.map((p) => p.text),
].join('\n');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    LicenseRegistry.reset();
    registerBundledLicenses();
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    LicenseRegistry.reset();
  });

  test('the player shows its GPL texts on every platform that ships it', () async {
    for (final platform in [TargetPlatform.iOS, TargetPlatform.macOS, TargetPlatform.android, TargetPlatform.windows]) {
      debugDefaultTargetPlatformOverride = platform;
      final mpv = await _registryText('mpv');
      expect(mpv, contains('mpv as a whole is licensed under the GNU General Public License'), reason: '$platform');
      expect(mpv, contains('Version 2, June 1991'), reason: '$platform');
      expect(await _registryText('FFmpeg'), contains('Version 3, 29 June 2007'), reason: '$platform');
      expect(await _registryText('libass'), contains('libass contributors'), reason: '$platform');
    }
  });

  test('a build only shows what it ships', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(await _registryText('SwiftyGif'), isNotEmpty);
    expect(await _registryText('LuaJIT'), isEmpty);
    expect(await _registryText('Mbed TLS'), isEmpty);

    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(await _registryText('Mbed TLS'), isNotEmpty);
    expect(await _registryText('MoltenVK'), isEmpty);

    // Apple TV gets the MPVKit libraries, without the iPhone packages.
    expect(_names(NativeBuild.tvos), containsAll(['mpv', 'FFmpeg', 'MoltenVK']));
    for (final name in ['SwiftyGif', 'Sentry Cocoa', 'LuaJIT', 'Sparkle']) {
      expect(_names(NativeBuild.tvos), isNot(contains(name)));
    }
  });

  test('Linux shows mpv only when libmpv is next to the app', () {
    final dir = Directory.systemTemp.createTempSync('pleya_licenses');
    addTearDown(() => dir.deleteSync(recursive: true));
    final executable = '${dir.path}/plezy';
    expect(NativeBuild.forLinuxExecutable(executable), NativeBuild.linux);

    File('${dir.path}/lib/libflutter_linux_gtk.so').createSync(recursive: true);
    expect(NativeBuild.forLinuxExecutable(executable), NativeBuild.linux);

    File('${dir.path}/lib/libmpv.so.2').createSync();
    expect(NativeBuild.forLinuxExecutable(executable), NativeBuild.linuxPortable);

    expect(_names(NativeBuild.linux), isNot(contains('mpv')));
    expect(_names(NativeBuild.linuxPortable), containsAll(['mpv', 'FFmpeg', 'libass']));
  });

  test('every file in assets/licenses is used, and every text exists', () {
    final files = Directory('assets/licenses').listSync().map((f) => f.uri.pathSegments.last).toSet();
    expect({for (final l in nativeLicenses) ...l.texts.map((t) => '$t.txt')}, files);
  });

  test('every Swift package has a licence', () {
    for (final (dir, build) in [('ios', NativeBuild.ios), ('macos', NativeBuild.macos), ('tvos', NativeBuild.tvos)]) {
      final resolved = File('$dir/Runner.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved');
      final pins = (jsonDecode(resolved.readAsStringSync()) as Map)['pins'] as List;
      final packages = {for (final pin in pins) (pin as Map)['identity'] as String}..remove('csqlite');
      expect(packages, isNotEmpty);
      expect(_names(build), containsAll(packages.map((p) => _swiftPackages[p] ?? p)), reason: dir);
    }
  });

  test('the Celluloid icon names its maker and licence', () async {
    final text = await _registryText('Celluloid icon');
    final icon = File('assets/player_icons/celluloid.svg').readAsStringSync();
    for (final part in ['GNOME Design Team', 'Adwaita Icon Template', 'creativecommons.org/licenses/by-sa/4.0/']) {
      expect(icon, contains(part));
      expect(text.replaceAll('\n', ' '), contains(part));
    }
  });
}
