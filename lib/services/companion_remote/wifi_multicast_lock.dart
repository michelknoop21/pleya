import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart';

import '../../utils/app_logger.dart';

/// Lets an Android phone hear the hosts' broadcast beacons.
///
/// Without a `WifiManager.MulticastLock` Android's packet filter drops every
/// broadcast the phone receives except its own DHCP, so a listener that is
/// bound correctly can stay silent. The lock costs battery: hold it only while
/// listening. Does nothing on other platforms.
class WifiMulticastLock {
  const WifiMulticastLock() : _android = null;

  @visibleForTesting
  const WifiMulticastLock.forTesting({required bool android}) : _android = android;

  final bool? _android;

  static const _channel = MethodChannel('com.pleya/multicast_lock');

  /// Not reference counted: acquiring twice needs one [release].
  Future<void> acquire() => _invoke('acquire');

  Future<void> release() => _invoke('release');

  Future<void> _invoke(String method) async {
    if (!(_android ?? Platform.isAndroid)) return;
    try {
      await _channel.invokeMethod<void>(method);
    } catch (e) {
      // Listening goes on without it: some phones and networks do let the beacons through.
      appLogger.w('LanDiscovery: Multicast lock $method failed', error: e);
    }
  }
}
