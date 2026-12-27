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
///
/// Asking the server takes time, and the player may show another title or
/// quality by the time it answers. [epoch] says which playback it was.
class LostStreamRecovery {
  LostStreamRecovery({required this.epoch, required this.reopen, required this.giveUp, required this.leave});

  /// Changes as soon as the player is on its way to another title or stream.
  final Object? Function() epoch;

  /// Opens the source again, at the given place or where the player is.
  /// Throws when that fails.
  final Future<LostStreamReopen> Function(Duration? at) reopen;

  /// Stop, tell the viewer and say whether to try again. The error is what
  /// reopening failed on, null when it was not tried again.
  final Future<bool> Function(Object? error) giveUp;

  /// The viewer does not want another try.
  final void Function() leave;

  static const Duration healthyAfter = Duration(minutes: 5);
  static const Duration _tick = Duration(seconds: 15);

  PlaybackStreamLease? _lease;
  bool _playing = false;
  bool _lost = false;
  bool _spent = false;
  bool _reopening = false;
  bool _lostAgain = false;
  bool _stopped = false;
  Timer? _healthy;
  int _healthyTicks = 0;

  /// The player took a new result over: whatever was lost belonged to the last
  /// one.
  void attach(PlaybackStreamLease? lease, {required bool playing}) {
    _lease?.onLost = null;
    _lease = lease;
    _lost = false;
    _lostAgain = false;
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

  /// The player failed or stopped early. When the stream is gone this takes it
  /// from here, otherwise [stands] handles it like any other. Neither happens
  /// when the player went on to something else before the answer came.
  Future<void> stopped(void Function() stands) async {
    final lease = _lease;
    if (lease == null) return stands();
    final asked = epoch();
    final gone = await lease.check();
    if (!identical(lease, _lease) || epoch() != asked) return;
    // It stopped because of this, whatever its last playing state was.
    if (gone) {
      _recover(null);
    } else {
      stands();
    }
  }

  /// The source refused a request while the buffer plays on. Asks whether the
  /// stream is gone, and leaves a paused player alone.
  void probe() => unawaited(_lease?.check());

  void dispose() {
    _lease?.onLost = null;
    _lease = null;
    _stopped = false;
    _healthy?.cancel();
  }

  void _onLost() {
    _lost = true;
    if (_playing) _recover(null);
  }

  void _recover(Duration? at) {
    if (!_lost || _stopped) return;
    if (_reopening) {
      _lostAgain = true;
      return;
    }
    if (_spent) return _stop(null);
    _spent = true;
    _healthyTicks = 0;
    _reopening = true;
    unawaited(_reopen(at));
  }

  Future<void> _reopen(Duration? at) async {
    final lost = _lease;
    _lostAgain = false;
    try {
      final outcome = await reopen(at);
      _reopening = false;
      if (outcome == LostStreamReopen.postponed) {
        _spent = false;
      } else if (_lostAgain && !identical(lost, _lease)) {
        // The new stream went while it was being set up.
        _recover(null);
      }
      _countHealthy();
    } catch (e) {
      _reopening = false;
      // Meanwhile someone opened something else: nothing left to report.
      if (_lease != null && identical(lost, _lease)) _stop(e);
    }
  }

  void _stop(Object? error) {
    _stopped = true;
    unawaited(_ask(error));
  }

  Future<void> _ask(Object? error) async {
    final again = await giveUp(error);
    // Something else plays by now, or the player is gone.
    if (!_stopped) return;
    if (!again) return leave();
    _stopped = false;
    _spent = false;
    _recover(null);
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
