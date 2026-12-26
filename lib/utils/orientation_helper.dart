import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'platform_detector.dart';

class OrientationHelper {
  static const _portrait = [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown];
  static const _all = [
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ];
  static final _AndroidDisplayObserver _displayObserver = _AndroidDisplayObserver();

  /// What the default asked for last, or null while the player owns the
  /// orientation.
  static bool? _defaultIsPortrait;

  /// Restores default orientation preferences based on device type.
  ///
  /// For phones: Locks to portrait-only (up and down)
  /// For tablets/desktop: Allows all orientations
  ///
  /// This should be called when leaving full-screen experiences like
  /// the video player to restore the app's default orientation behavior.
  static void restoreDefaultOrientations(BuildContext context) {
    unawaited(applyDefaultOrientations(isPhone: PlatformDetector.isPhone(context)));
  }

  /// [restoreDefaultOrientations] for a caller without a usable context, which
  /// cached [isPhone].
  ///
  /// Android goes by the display instead: the lock is on the whole activity and
  /// outlives the window it was asked in, so a tablet started in a narrow split
  /// window would stay in portrait once it fills the screen. A foldable changes
  /// its display, so there the default is asked again when that happens.
  static Future<void> applyDefaultOrientations({required bool isPhone}) {
    final androidPhone = _isAndroidPhoneDisplay();
    if (androidPhone != null) _displayObserver.attach();
    return _applyDefault(portrait: androidPhone ?? isPhone);
  }

  static Future<void> _applyDefault({required bool portrait}) {
    _defaultIsPortrait = portrait;
    return SystemChrome.setPreferredOrientations(portrait ? _portrait : _all);
  }

  /// Null when the display does not decide: not Android, or a TV.
  static bool? _isAndroidPhoneDisplay() {
    if (defaultTargetPlatform != TargetPlatform.android || PlatformDetector.isTV()) return null;
    final display = WidgetsBinding.instance.platformDispatcher.views.first.display;
    return display.size.shortestSide / display.devicePixelRatio < PlatformDetector.androidTabletShortestSide;
  }

  static void _onMetricsChanged() {
    if (_defaultIsPortrait == null) return;
    final portrait = _isAndroidPhoneDisplay();
    if (portrait == null || portrait == _defaultIsPortrait) return;
    unawaited(_applyDefault(portrait: portrait));
  }

  /// Sets orientation to landscape-only mode.
  ///
  /// Used by the video player to force landscape orientation during playback.
  static void setLandscapeOrientation() {
    _defaultIsPortrait = null;
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
  }

  /// Lets the video player turn freely, on every device.
  static Future<void> allowAllOrientations() {
    _defaultIsPortrait = null;
    return SystemChrome.setPreferredOrientations(DeviceOrientation.values);
  }

  /// Restores the app's default visible system UI mode.
  ///
  /// Should be called when exiting full-screen mode.
  static Future<void> restoreSystemUI() async {
    // Explicitly show both overlays first to clear any legacy immersive flags.
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: SystemUiOverlay.values);
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }
}

/// Follows the display for as long as the app runs: the widget that asks for
/// the default at launch is replaced right after.
class _AndroidDisplayObserver with WidgetsBindingObserver {
  void attach() {
    WidgetsBinding.instance
      ..removeObserver(this)
      ..addObserver(this);
  }

  @override
  void didChangeMetrics() => OrientationHelper._onMetricsChanged();
}
