import 'dart:async';

import 'motion_rules.dart';
import 'motion_watch_target.dart';

// Runs kept per animation. Frame timings arrive up to about a second late, so a short history is enough.
const int _keptRuns = 32;

/// What the watchdog knows about one watched animation: when it ran, and how frames went.
///
/// Times are timeline microseconds, the clock `FrameTiming` stamps use.
class MotionWatchRecord {
  /// The most motion the watchdog leaves it.
  MotionMode cap = MotionMode.full;

  /// Times it was cut back; each one doubles the wait before it tries again.
  int cuts = 0;

  /// Lifts one step of the cut when it fires.
  Timer? recover;

  /// The wait [recover] was set for, so it can start over when the animation is watched again.
  Duration recoverWait = Duration.zero;

  /// When the latest run started; breaks ties between animations that always run together.
  int lastStart = 0;

  /// Frames it ran through alone, and how many were slow.
  int soloFrames = 0, soloSlow = 0;

  /// Frames it ran through with other watched animations, and how many were slow.
  int sharedFrames = 0, sharedSlow = 0;

  /// Frames other watched animations ran through while it didn't run at all, and how many were slow.
  int withoutFrames = 0, withoutSlow = 0;

  /// Animations it ran with since it was last judged.
  final Set<MotionWatchTarget> partners = {};

  final List<(int, int?)> _runs = [];

  /// Whether a run is open.
  bool get running => _runs.isNotEmpty && _runs.last.$2 == null;

  /// Frames counted for it since it was last judged.
  int get counted => soloFrames + sharedFrames;

  /// A run started at [at]; nothing when one is already open.
  void started(int at) {
    if (running) return;
    _runs.add((at, null));
    lastStart = at;
    if (_runs.length > _keptRuns) _runs.removeAt(0);
  }

  /// The open run stopped at [at].
  void stopped(int at) {
    if (running) _runs.last = (_runs.last.$1, at);
  }

  /// Whether it ran through all of [from] to [to].
  bool covers(int from, int to) {
    for (final (start, end) in _runs) {
      if (start <= from && (end == null || end >= to)) return true;
    }
    return false;
  }

  /// Whether it ran at any moment between [from] and [to].
  bool touches(int from, int to) {
    for (final (start, end) in _runs) {
      if (start <= to && (end == null || end >= from)) return true;
    }
    return false;
  }

  /// A frame it ran through, [alone] or not.
  void addFrame({required bool slow, required bool alone}) {
    if (alone) {
      soloFrames++;
      if (slow) soloSlow++;
    } else {
      sharedFrames++;
      if (slow) sharedSlow++;
    }
  }

  /// A frame others ran through without it.
  void addWithout({required bool slow}) {
    withoutFrames++;
    if (slow) withoutSlow++;
    // Halving keeps it about the recent past for an animation that seldom runs.
    if (withoutFrames < 600) return;
    withoutFrames ~/= 2;
    withoutSlow ~/= 2;
  }

  /// Starts counting afresh after a judgement.
  void clearCounts() {
    soloFrames = soloSlow = sharedFrames = sharedSlow = withoutFrames = withoutSlow = 0;
    partners.clear();
  }
}

/// Frames with no watched animation running: how slow the page is anyway.
class FrameBaseline {
  int _frames = 0;
  int _slow = 0;

  /// Share of those frames that were slow; 0 before any.
  double get ratio => _frames == 0 ? 0 : _slow / _frames;

  /// One more such frame.
  void add({required bool slow}) {
    _frames++;
    if (slow) _slow++;
    // Halving keeps the baseline about the recent past.
    if (_frames < 600) return;
    _frames ~/= 2;
    _slow ~/= 2;
  }

  /// Forgets every frame.
  void clear() => _frames = _slow = 0;
}
