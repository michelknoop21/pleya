import 'dart:async';

import 'playback_initialization_types.dart';

/// What reopening the source did.
enum LostStreamReopen {
  /// The player has a new stream at the same place.
  reopened,

  /// Something else holds the player, such as a title change under way. The
  /// loss stands and is taken up again when playback goes on.
  postponed,
}

/// Brings a player back whose stream credential the server ended
/// ([PlaybackStreamLease]).
///
/// It reopens the source once, by itself, and only when the player still needs
/// it: a paused player waits until someone plays on or seeks. After
/// [healthyAfter] of playing it may do so again, so a phone that is away twice
/// during a film comes back twice, while two players cannot keep taking the
/// place from each other. Otherwise [giveUp] stops the player and asks.
class LostStreamRecovery {
  LostStreamRecovery({required this.reopen, required this.giveUp});

  /// Opens the source again, at the given place or where the player is.
  /// Throws when that fails.
  final Future<LostStreamReopen> Function(Duration? at) reopen;

  /// Stop, tell the viewer and offer [retry]. The error is what reopening
  /// failed on, null when it was not tried again.
  final void Function(Object? error) giveUp;

  static const Duration healthyAfter = Duration(minutes: 5);
  static const Duration _tick = Duration(seconds: 15);

  PlaybackStreamLease? _lease;
  bool _playing = false;
  bool _lost = false;
  bool _spent = false;
  bool _reopening = false;
  bool _stopped = false;
  Timer? _healthy;
  int _healthyTicks = 0;

  /// The player took a new result over: whatever was lost belonged to the last
  /// one.
  void attach(PlaybackStreamLease? lease, {required bool playing}) {
    _lease?.onLost = null;
    _lease = lease;
    _lost = false;
    _stopped = false;
    _playing = playing;
    lease?.onLost = _onLost;
    lease?.setPlaying(playing);
    _countHealthy();
  }

  void setPlaying(bool playing) {
    _playing = playing;
    _lease?.setPlaying(playing);
    _countHealthy();
    if (playing) _recover(null);
  }

  /// True when the stream was gone and the seek went into reopening it there.
  bool seek(Duration target) {
    if (!_lost || _stopped || _reopening) return false;
    _recover(target);
    return true;
  }

  /// The player failed or stopped early. True when the stream was gone, so this
  /// takes it from here.
  Future<bool> check() async {
    final lease = _lease;
    if (lease == null) return false;
    final gone = await lease.check();
    if (!gone) return false;
    // It stopped because of this, whatever its last playing state was.
    if (identical(lease, _lease)) _recover(null);
    return true;
  }

  /// The source refused a request while the buffer plays on. Asks whether the
  /// stream is gone, and leaves a paused player alone.
  void probe() => unawaited(_lease?.check());

  /// The viewer asked for another try.
  void retry() {
    if (!_stopped) return;
    _stopped = false;
    _spent = false;
    _recover(null);
  }

  void dispose() {
    _lease?.onLost = null;
    _lease = null;
    _healthy?.cancel();
  }

  void _onLost() {
    _lost = true;
    if (_playing) _recover(null);
  }

  void _recover(Duration? at) {
    if (!_lost || _reopening || _stopped) return;
    if (_spent) return _stop(null);
    _spent = true;
    _healthyTicks = 0;
    _reopening = true;
    unawaited(_reopen(at));
  }

  Future<void> _reopen(Duration? at) async {
    final lost = _lease;
    try {
      final outcome = await reopen(at);
      _reopening = false;
      if (outcome == LostStreamReopen.postponed) _spent = false;
      _countHealthy();
    } catch (e) {
      _reopening = false;
      // Meanwhile someone opened something else: nothing left to report.
      if (_lease != null && identical(lost, _lease)) _stop(e);
    }
  }

  void _stop(Object? error) {
    _stopped = true;
    giveUp(error);
  }

  /// Counts only while playing after a reopen, in steps rather than one timer,
  /// so a pause does not start the five minutes over.
  void _countHealthy() {
    if (!_spent || !_playing || _lost) {
      _healthy?.cancel();
      _healthy = null;
      return;
    }
    _healthy ??= Timer.periodic(_tick, (timer) {
      if (++_healthyTicks * _tick.inSeconds < healthyAfter.inSeconds) return;
      timer.cancel();
      _healthy = null;
      _spent = false;
    });
  }
}
