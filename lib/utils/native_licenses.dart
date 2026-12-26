import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'platform_detector.dart';

/// What a build of Pleya ships natively. Each has its own set of libraries.
enum NativeBuild {
  ios,
  tvos,
  macos,
  android,
  windows,
  linux,

  /// The portable Linux tarball. The deb, rpm and pacman packages use the
  /// libmpv of the distribution instead and count as [linux].
  linuxPortable;

  static NativeBuild get current => switch (defaultTargetPlatform) {
    TargetPlatform.iOS => PlatformDetector.isAppleTV() ? tvos : ios,
    TargetPlatform.macOS => macos,
    TargetPlatform.windows => windows,
    TargetPlatform.linux => forLinuxExecutable(Platform.resolvedExecutable),
    TargetPlatform.android || TargetPlatform.fuchsia => android,
  };

  /// `build.yml` copies libmpv next to the app for the tarball only.
  static NativeBuild forLinuxExecutable(String executable) {
    final lib = Directory('${File(executable).parent.path}/lib');
    final hasMpv = lib.existsSync() && lib.listSync().any((f) => f.uri.pathSegments.last.startsWith('libmpv.so'));
    return hasMpv ? linuxPortable : linux;
  }
}

/// A native library and its licence texts, as file names in `assets/licenses/`.
typedef NativeLicense = ({String name, List<String> texts, Set<NativeBuild> builds});

const _mpvKit = {NativeBuild.ios, NativeBuild.tvos, NativeBuild.macos};
const _iosAndMacos = {NativeBuild.ios, NativeBuild.macos};
const _allMpv = {..._mpvKit, NativeBuild.android, NativeBuild.windows, NativeBuild.linuxPortable};
const _desktopRunners = {NativeBuild.windows, NativeBuild.linux, NativeBuild.linuxPortable};

/// The libraries that are linked or copied into a build, per build.
///
/// The texts are the unchanged licence files of the versions Pleya ships; where
/// and which is in `docs/reports/2026-12-26-licentiefeiten.md`. Not listed: the
/// codecs and other libraries inside the Windows libmpv, the other system
/// libraries in the Linux tarball, and Android libraries that come in through
/// Gradle and Google. `NOTICE` says so too.
const nativeLicenses = <NativeLicense>[
  // mpv is GPL-2.0-or-later. Built with FFmpeg under GPL-3.0-or-later.
  (name: 'mpv', texts: ['mpv', 'gpl-2.0', 'gpl-3.0'], builds: _allMpv),
  (name: 'FFmpeg', texts: ['ffmpeg', 'gpl-3.0', 'lgpl-2.1'], builds: _allMpv),
  (name: 'libass', texts: ['libass'], builds: _allMpv),
  (name: 'FreeType', texts: ['freetype'], builds: _allMpv),
  (name: 'FriBidi', texts: ['lgpl-2.1'], builds: _allMpv),
  (name: 'HarfBuzz', texts: ['harfbuzz'], builds: _allMpv),
  (name: 'libplacebo', texts: ['lgpl-2.1'], builds: _allMpv),
  (name: 'libunibreak', texts: ['libunibreak'], builds: {..._mpvKit, NativeBuild.android, NativeBuild.windows}),
  (name: 'dav1d', texts: ['dav1d'], builds: {..._mpvKit, NativeBuild.android, NativeBuild.windows}),
  (name: 'uavs3d', texts: ['uavs3d'], builds: _mpvKit),
  (name: 'libdovi', texts: ['libdovi'], builds: {..._mpvKit, NativeBuild.android}),
  (name: 'libbluray', texts: ['lgpl-2.1'], builds: {..._mpvKit, NativeBuild.windows}),
  (name: 'uchardet', texts: ['uchardet'], builds: {..._mpvKit, NativeBuild.windows}),
  (name: 'Little CMS', texts: ['lcms2'], builds: {..._mpvKit, NativeBuild.windows}),
  (name: 'MoltenVK', texts: ['apache-2.0'], builds: _mpvKit),
  (name: 'shaderc', texts: ['apache-2.0'], builds: {..._mpvKit, NativeBuild.windows, NativeBuild.linuxPortable}),
  (name: 'SPIRV-Cross', texts: ['apache-2.0'], builds: {NativeBuild.windows}),
  (name: 'OpenSSL', texts: ['apache-2.0'], builds: {..._mpvKit, NativeBuild.windows}),
  (name: 'LuaJIT', texts: ['luajit'], builds: {NativeBuild.macos, NativeBuild.windows}),
  (name: 'Lua', texts: ['lua'], builds: {NativeBuild.android}),
  (name: 'Mbed TLS', texts: ['apache-2.0'], builds: {NativeBuild.android}),
  // Fontconfig and Expat come with the second libass on Android.
  (name: 'Fontconfig', texts: ['fontconfig'], builds: {NativeBuild.android, NativeBuild.windows}),
  (name: 'Expat', texts: ['expat'], builds: {NativeBuild.android}),
  (name: 'AndroidX Media3', texts: ['apache-2.0'], builds: {NativeBuild.android}),
  (name: 'Jellyfin Media3 FFmpeg decoder', texts: ['gpl-3.0'], builds: {NativeBuild.android}),
  (name: 'Sentry Android', texts: ['sentry-java'], builds: {NativeBuild.android}),
  (name: 'Sentry Cocoa', texts: ['sentry-cocoa'], builds: _iosAndMacos),
  (name: 'Sentry Native', texts: ['sentry-native'], builds: _desktopRunners),
  (name: 'Crashpad', texts: ['apache-2.0'], builds: _desktopRunners),
  (name: 'simdutf', texts: ['simdutf'], builds: _desktopRunners),
  (name: 'SDL', texts: ['sdl'], builds: {NativeBuild.windows}),
  (name: 'Sparkle', texts: ['sparkle'], builds: {NativeBuild.macos}),
  (name: 'Vulkan Loader', texts: ['vulkan-loader', 'apache-2.0'], builds: {NativeBuild.windows}),
  (name: 'WinSparkle', texts: ['winsparkle'], builds: {NativeBuild.windows}),
  (name: 'DKImagePickerController', texts: ['dkimagepickercontroller'], builds: {NativeBuild.ios}),
  (name: 'DKPhotoGallery', texts: ['dkphotogallery'], builds: {NativeBuild.ios}),
  (name: 'DKCamera', texts: ['dkcamera'], builds: {NativeBuild.ios}),
  (name: 'SDWebImage', texts: ['sdwebimage'], builds: {NativeBuild.ios}),
  (name: 'SwiftyGif', texts: ['swiftygif'], builds: {NativeBuild.ios}),
  (name: 'TOCropViewController', texts: ['tocropviewcontroller'], builds: {NativeBuild.ios}),
];

Stream<LicenseEntry> nativeLicenseEntries(NativeBuild build) async* {
  for (final library in nativeLicenses) {
    if (!library.builds.contains(build)) continue;
    for (final text in library.texts) {
      yield LicenseEntryWithLineBreaks([library.name], await rootBundle.loadString('assets/licenses/$text.txt'));
    }
  }
}
