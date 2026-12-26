import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pleya/utils/bundled_licenses.dart';
import 'package:pleya/utils/native_licenses.dart';
import 'package:pleya/utils/platform_detector.dart';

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

/// The texts as checked against their source. A new version of a library may
/// bring a new text; compare it with the source before changing a sum here.
const _checksums = {
  'apache-2.0': 'cfc7749b96f63bd31c3c42b5c471bf756814053e847c10f3eb003417bc523d30',
  'dav1d': 'dd92c3c2247c5651606fc23a5e2d6a1ebc5ace9a3e49cbde0e12f05ad1cb1ee5',
  'dkcamera': '5b2ac8951f9a39dacd520aefebd266ad1ced0066ac1d397ceaa0c45c4072a2fe',
  'dkimagepickercontroller': '5b2ac8951f9a39dacd520aefebd266ad1ced0066ac1d397ceaa0c45c4072a2fe',
  'dkphotogallery': '5b2ac8951f9a39dacd520aefebd266ad1ced0066ac1d397ceaa0c45c4072a2fe',
  'expat': '31b15de82aa19a845156169a17a5488bf597e561b2c318d159ed583139b25e87',
  'ffmpeg': '2e1d16c72fd74e12063776371da757322f8b77589386532f4fd8634bde7de1af',
  'fontconfig': '51a51aa9823704fd90bccc616cdd17ebabb5b2b3e9cbde886ca02c7002288067',
  'freetype': '5a5ee54c5001bbad1cdc1a57cc3dd4c42199b2da09d39c7ee41fab002d02967f',
  'gpl-2.0': 'edaef632cbb643e4e7a221717a6c441a4c1a7c918e6e4d56debc3d8739b233f6',
  'gpl-3.0': '8ceb4b9ee5adedde47b31e975c1d90c73ad27b6b165a1dcd80c7c545eb65b903',
  'harfbuzz': 'ba8f810f2455c2f08e2d56bb49b72f37fcf68f1f4fade38977cfd7372050ad64',
  'lcms2': '6dbd60437f8ef91d8de1f08ad75882547fd4931bfcc3566a0735f28db1484d31',
  'lgpl-2.1': '246041b6ecf9bc32d718a62c57877c78b5eb397b6467e74ed7ae2626ab189c30',
  'libass': 'f7e30699d02798351e7f839e3d3bfeb29ce65e44efa7735c225464c4fd7dfe9c',
  'libdovi': 'f35d4515dd8d81c7996af2b20e9605561d1af0c21bc12ba7cc4fa4c60aed2178',
  'libunibreak': '0c57e2ec42ece17791a75d2f9b2f8e0663181be008667a507f765b3ef22522db',
  'lua': '860472c7edc6c2eb0c69b4887c974954052686be3d8bfc5cadbb1e8bce9ebed4',
  'luajit': '6cda3076a8c09b31bb1f90da614ea89e7ee194589626eeac613e522849604e47',
  'mpv': 'bfe9ee4cceabcb8ecbfadf208d04156f73d801e6a57369a5606bb8341e204a23',
  'sdl': '97f35b302b361680ec1e891e95d2d52097bb95abff361434916d99dc1305f127',
  'sdwebimage': 'db5ae21958ad3871339a53acfabc7e9c20553a35761878dfd304573de1e88740',
  'sentry-cocoa': '1784335a04bbe8014b9bf0f6a373f7b3804855792545702199dbdd6e2c5b6ad1',
  'sentry-java': 'c90147c075a17f4aecfea27a56510ddf7c76508c8488df533623402008b9d052',
  'sentry-native': '5ef07a3d95f1f779c1597c0fbaecbb7ba242128ff0587ed1e3214c7ac6154523',
  'simdutf': 'fc8dbc04e03ad4efc08a647ffe7f995b811a95bc04c0e85a56d5277c6593fa5f',
  'sparkle': '389a4e4e9a32f059775b13a06e25a591445ba229d2838d26dd3e7c0c45127cfe',
  'swiftygif': 'ca136c5ebb10cf8ee95b08222ee6acc92da0bd67ff6633abbde614c28ad07634',
  'tocropviewcontroller': 'fa13e446b712520f35bf36b66e055fa72874cde0e2061589a561e162a36fbe31',
  'uavs3d': '5a8dcb7da222df8a81b6e334000f859248196335e2d28e1db9f3c552827d7cdf',
  'uchardet': '107a29ccdd2d778aa2df5462f85dddfa099059abd22e064e07ec2cc9bafc37cd',
  'vulkan-loader': 'ff05ecc33085c70ace88bd1be3850c476f4cdf9bb6774f119793a177a6bceaa9',
  'winsparkle': '77e5d5588e30ba57883047f1f2eaed8025cddb4797339d3ea0519c51666e84af',
};

/// What each build links, from `Package.swift` of MPVKit, `depinfo.sh` of
/// libmpv-android and the Gradle, CMake and Swift files of the app.
const _mpvKit = {
  'mpv', 'FFmpeg', 'libass', 'FreeType', 'FriBidi', 'HarfBuzz', 'libplacebo', 'libunibreak', 'dav1d', //
  'uavs3d', 'libdovi', 'libbluray', 'uchardet', 'Little CMS', 'MoltenVK', 'shaderc', 'OpenSSL',
};
const _expected = {
  NativeBuild.tvos: _mpvKit,
  NativeBuild.ios: {
    ..._mpvKit, 'Sentry Cocoa', 'DKImagePickerController', 'DKPhotoGallery', 'DKCamera', 'SDWebImage', //
    'SwiftyGif', 'TOCropViewController',
  },
  NativeBuild.macos: {..._mpvKit, 'LuaJIT', 'Sentry Cocoa', 'Sparkle'},
  NativeBuild.android: {
    'mpv', 'FFmpeg', 'libass', 'FreeType', 'FriBidi', 'HarfBuzz', 'libplacebo', 'libunibreak', 'dav1d', //
    'libdovi', 'Lua', 'Mbed TLS', 'Fontconfig', 'Expat', 'AndroidX Media3', 'Jellyfin Media3 FFmpeg decoder',
    'Sentry Android',
  },
};

/// A line that only the library's own text has.
const _ownLine = {
  'FreeType': 'The FreeType Project LICENSE',
  'HarfBuzz': 'HarfBuzz is licensed under',
  'libass': 'libass contributors',
  'libunibreak': 'Wu Yongwei',
  'dav1d': 'VideoLAN and dav1d authors',
  'uavs3d': 'Peking University Shenzhen',
  'libdovi': 'quietvoid',
  'uchardet': 'MOZILLA PUBLIC LICENSE',
  'Little CMS': 'Marti Maria',
  'LuaJIT': 'LuaJIT',
  'Lua': 'Lua.org, PUC-Rio',
  'Fontconfig': 'Keith Packard',
  'Expat': 'Expat maintainers',
  'Sentry Android': 'Sentry',
  'Sentry Cocoa': 'Sentry',
  'Sentry Native': 'Sentry',
  'simdutf': 'simdutf',
  'SDL': 'Sam Lantinga',
  'Sparkle': 'Andy Matuschak',
  'Vulkan Loader': 'LunarG',
  'WinSparkle': 'Vaclav Slavik',
  'DKImagePickerController': 'Bannings',
  'DKPhotoGallery': 'Bannings',
  'DKCamera': 'Bannings',
  'SDWebImage': 'Olivier Poitrey',
  'SwiftyGif': 'Alexis Creuzot',
  'TOCropViewController': 'Tim',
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
    TvDetectionService.debugSetAppleTVOverride(null);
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

    // An Apple TV says it is iOS, but has none of the iPhone packages.
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    TvDetectionService.debugSetAppleTVOverride(true);
    expect(await _registryText('MoltenVK'), isNotEmpty);
    expect(await _registryText('SwiftyGif'), isEmpty);
  });

  test('every build lists exactly the libraries it links', () {
    for (final MapEntry(key: build, value: names) in _expected.entries) {
      expect(_names(build), names, reason: build.name);
    }
  });

  test('the texts are whole and unchanged', () {
    final sums = {
      for (final f in Directory('assets/licenses').listSync().whereType<File>())
        f.uri.pathSegments.last.replaceFirst('.txt', ''): '${sha256.convert(f.readAsBytesSync())}',
    };
    expect(sums, _checksums);
  });

  test('every library shows its own text', () {
    const shared = {'gpl-2.0', 'gpl-3.0', 'lgpl-2.1', 'apache-2.0'};
    for (final library in nativeLicenses) {
      final own = library.texts.where((t) => !shared.contains(t));
      if (own.isEmpty || library.name == 'mpv' || library.name == 'FFmpeg') continue;
      final text = File('assets/licenses/${own.single}.txt').readAsStringSync();
      expect(_ownLine, contains(library.name));
      expect(text, contains(_ownLine[library.name]), reason: library.name);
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
