/// The `User-Agent` Trakt and Simkl ask for: the app name and its version,
/// nothing about the user or the device.
class TrackerUserAgent {
  TrackerUserAgent._();

  static const String _app = 'Pleya';
  static String _value = _app;

  static String get value => _value;

  /// Called once at startup. A version that is not a plain version number is
  /// left out, so nothing else can end up in the header.
  static void setAppVersion(String version) =>
      _value = RegExp(r'^[0-9]+(\.[0-9]+)*$').hasMatch(version) ? '$_app/$version' : _app;
}
