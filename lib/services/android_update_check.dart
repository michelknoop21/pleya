import 'dart:convert';
import 'dart:io' show HttpClient, Platform;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

/// The release that `pleya.app/install` hands out, as its version file names it.
typedef AndroidRelease = ({int versionCode, String versionName, DateTime published});

/// Reads which Android version is on the download page (A-27, AN-9).
///
/// The version file is written by `scripts/android_apk_publish.sh`, and only
/// once the APK it describes is the one the page serves. The app never
/// downloads or installs anything: the notice points at [installPage], a
/// constant, never at an address from the file.
class AndroidUpdateCheck {
  AndroidUpdateCheck._();

  static final Uri versionFile = Uri.parse('https://pleya.app/android-version.json');
  static final Uri installPage = Uri.parse('https://pleya.app/install');

  static const Duration _timeout = Duration(seconds: 8);
  static const int _maxBytes = 4096;

  static const bool _buildFlag = bool.fromEnvironment('ENABLE_ANDROID_UPDATE_CHECK', defaultValue: false);

  @visibleForTesting
  static bool? debugEnabledOverride;

  @visibleForTesting
  static http.Client Function()? debugClientFactory;

  static bool get isEnabled => debugEnabledOverride ?? enabledFor(isAndroid: Platform.isAndroid, buildFlag: _buildFlag);

  @visibleForTesting
  static bool enabledFor({required bool isAndroid, required bool buildFlag}) => isAndroid && buildFlag;

  /// Plain dart:io on purpose. The app's own client is Cronet, whose default
  /// User-Agent names the Android version and the device model.
  @visibleForTesting
  static http.Client createClient() => IOClient(HttpClient()..userAgent = 'Pleya');

  /// Throws on anything but a complete, valid file from [versionFile] itself:
  /// another status (a redirect included), too many bytes, too slow, broken.
  static Future<AndroidRelease> fetch() async {
    final client = (debugClientFactory ?? createClient)();
    try {
      return parse(await readBytes(client, versionFile).timeout(_timeout));
    } finally {
      client.close();
    }
  }

  @visibleForTesting
  static Future<List<int>> readBytes(http.Client client, Uri uri) async {
    final response = await client.send(http.Request('GET', uri)..followRedirects = false);
    if (response.statusCode != 200) throw FormatException('version file: HTTP ${response.statusCode}');
    final bytes = <int>[];
    await for (final chunk in response.stream) {
      bytes.addAll(chunk);
      if (bytes.length > _maxBytes) throw const FormatException('version file: too large');
    }
    return bytes;
  }

  static final RegExp _name = RegExp(r'^\d{1,4}(\.\d{1,4}){1,3}$');
  static final RegExp _time = RegExp(r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$');

  /// Highest version code Android accepts.
  static const int _maxVersionCode = 2100000000;

  @visibleForTesting
  static AndroidRelease parse(List<int> bytes) {
    final data = jsonDecode(utf8.decode(bytes));
    if (data case {
      'versionCode': final int code,
      'versionName': final String name,
      'published': final String at,
    } when code > 0 && code <= _maxVersionCode && _name.hasMatch(name) && _time.hasMatch(at)) {
      return (versionCode: code, versionName: name, published: DateTime.parse(at));
    }
    throw const FormatException('version file: unexpected content');
  }
}
