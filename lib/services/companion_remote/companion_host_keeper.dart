import 'dart:async';

import '../../utils/app_logger.dart';

/// Keeps a Companion Remote host alive (Pleya Fly, the remote).
///
/// The host used to start once, at app start. A start that failed then, because
/// a Pleya Server account was not bound yet or the network was not up, left the
/// Apple TV invisible until Pleya restarted. This retries a failed start, and a
/// watchdog brings back a host that stopped or went stale: a provider replaced
/// by a profile switch, or addresses that changed after sleep.
class CompanionHostKeeper {
  CompanionHostKeeper({
    required this.wanted,
    required this.isRunning,
    required this.start,
    this.isStale,
    this.stop,
    this.refresh,
    this.retryDelays = const [Duration(seconds: 5), Duration(seconds: 15), Duration(seconds: 30)],
    this.watchEvery = const Duration(seconds: 60),
  });

  /// Whether a host should run now (setting on, online, in the foreground).
  final Future<bool> Function() wanted;
  final bool Function() isRunning;

  /// Starts the host; true when it runs afterwards.
  final Future<bool> Function() start;

  /// A host that runs but cannot be reached any more; it is stopped and started again.
  final Future<bool> Function()? isStale;
  final Future<void> Function()? stop;

  /// Runs on every check of a healthy host, for upkeep that must not wait for
  /// a restart (identities that were incomplete at start).
  final Future<void> Function()? refresh;

  /// Quick retries after a failed start; after the last one the watchdog takes over.
  final List<Duration> retryDelays;
  final Duration watchEvery;

  Timer? _retry;
  Timer? _watchdog;
  Future<void>? _running;
  int _failures = 0;
  bool _disposed = false;

  /// Starts the host when it is wanted and not running. Safe to call often:
  /// one check runs at a time, and later callers share it.
  Future<void> ensure() {
    if (_disposed) return Future.value();
    _watchdog ??= Timer.periodic(watchEvery, (_) => unawaited(ensure()));
    return _running ??= _ensure().whenComplete(() => _running = null);
  }

  Future<void> _ensure() async {
    _retry?.cancel();
    _retry = null;
    try {
      if (!await wanted()) {
        _failures = 0;
        return;
      }
      if (isRunning()) {
        final stale = isStale;
        if (stale == null || !await stale()) {
          _failures = 0;
          await refresh?.call();
          return;
        }
        appLogger.i('CompanionRemote: Host is no longer reachable, starting it again');
        await stop?.call();
        // The stop may decline (a device connected meanwhile); then leave it.
        if (isRunning()) return;
      }
      if (_disposed) return;
      // Another path (the lifecycle, a setting) may have started it meanwhile;
      // then this start reports false while the host runs.
      if (await start() || isRunning()) {
        _failures = 0;
        return;
      }
    } catch (e) {
      appLogger.w('CompanionRemote: Keeping the host alive failed (${e.runtimeType})');
    }
    if (_disposed) return;
    if (_failures < retryDelays.length) {
      final delay = retryDelays[_failures++];
      appLogger.i('CompanionRemote: Host did not start, trying again in ${delay.inSeconds} s');
      _retry = Timer(delay, () => unawaited(ensure()));
    }
  }

  void dispose() {
    _disposed = true;
    _retry?.cancel();
    _watchdog?.cancel();
  }
}
