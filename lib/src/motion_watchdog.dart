import 'dart:async';
import 'dart:developer' show Timeline;
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import 'frame_limit.dart';
import 'motion_rules.dart';
import 'motion_watch_group.dart';
import 'motion_watch_judge.dart';
import 'motion_watch_target.dart';
import 'motion_watchdog_config.dart';

export 'motion_watch_target.dart';
export 'motion_watchdog_config.dart';

// FrameTiming stamps come from the engine's clock, which is the Dart timeline clock.
int _timelineNow() => Timeline.now;

/// Watches frame times while each animation runs, and cuts back only the one that makes frames slow:
/// full to reduced, then to still. It tries again after a while, waiting longer each time it is cut again.
///
/// A frame counts for an animation only if it ran through the frame's whole span, from vsync to raster end.
/// An animation is judged by the frames it ran through alone when there are enough of them; when it mostly
/// ran with others, it is blamed only if frames were slow with it and not when the others ran without it; and
/// when they always ran together, the heaviest kind is cut first, then the one started last.
///
/// Animations with a label (a controller's `debugLabel`, an attachment's or ticker's `label`) are judged and cut
/// together by that label, and the cut outlives them for the session (recovering as usual), so identical tiles are
/// cut as one and a screen opened again starts at its cut. An animation whose label is just its class name counts
/// as unlabelled and is judged on its own.
class MotionWatchdog {
  MotionWatchdog._();

  /// The single instance.
  static final MotionWatchdog i = MotionWatchdog._();

  /// The rules in use; set by `DeviceProfile.i.init`.
  MotionWatchdogConfig config = const MotionWatchdogConfig();

  /// Called when an animation is cut back or allowed more again, for logs and reports.
  void Function(MotionWatchTarget target, MotionMode cap)? onCap;

  /// The clock run times are stamped with, in microseconds; tests may replace it.
  @visibleForTesting
  int Function() clock = _timelineNow;

  final Map<Object, MotionWatchGroup> _groups = {};
  final Map<MotionWatchTarget, MotionWatchGroup> _groupOf = {};
  late final MotionWatchJudge _judging = MotionWatchJudge(() => config);
  bool _listening = false;

  /// Starts judging [target], if its class is watched.
  void watch(MotionWatchTarget target) {
    if (!config.enabled || !config.kinds.contains(target.kind) || _groupOf.containsKey(target)) return;
    final label = target.watchLabel;
    final key = label == target.kind.name ? target : label;
    final group = _groups.putIfAbsent(key, () => MotionWatchGroup(key, label, target.kind));
    _groupOf[target] = group;
    group.members.add(target);
    // Its wait to try again starts over now that it is back on screen.
    if (group.members.length == 1 && group.record.cap != MotionMode.full) _schedule(group, group.record.recoverWait);
    if (target.isAnimating) group.mark(target, running: true, at: clock());
    // A tile joins its siblings' cut, and a screen opened again starts at the cut its label earned.
    if (group.record.cap != MotionMode.full) target.capMotion(group.record.cap);
    if (_listening) return;
    _listening = true;
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
  }

  /// Stops judging [target], such as when it is disposed.
  void unwatch(MotionWatchTarget target) {
    final group = _groupOf.remove(target);
    if (group == null) return;
    group.leave(target, clock());
    // An empty group keeps its cut but doesn't recover while nothing on screen could show it.
    if (group.members.isEmpty) group.record.recover?.cancel();
    if (group.members.isEmpty && !group.named) _groups.remove(group.key);
    if (_groupOf.isNotEmpty || !_listening) return;
    _listening = false;
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
  }

  /// Tells the watchdog the moment [target] starts or stops moving, so frames are matched to it exactly.
  /// Targets that don't call it are checked when frame timings arrive, which is later and so counts fewer frames.
  void markRunning(MotionWatchTarget target, {required bool running}) {
    _groupOf[target]?.mark(target, running: running, at: clock());
  }

  /// The watched animations cut back right now, by label, for debugging.
  Map<String, String> get report => {
    for (final group in _groups.values)
      if (group.members.isNotEmpty && group.record.cap != MotionMode.full) group.watchLabel: group.record.cap.name,
  };

  /// Feeds [timings] as if the engine reported them, so tests can drive the judging.
  @visibleForTesting
  void addTimingsForTest(List<FrameTiming> timings) => _onTimings(timings);

  /// Forgets every watched animation, the baseline, the clock and the callbacks, so tests start clean.
  @visibleForTesting
  void resetForTest() {
    for (final group in _groups.values) {
      group.record.recover?.cancel();
    }
    _groups.clear();
    _groupOf.clear();
    _judging.clear();
    if (_listening) SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    _listening = false;
    config = const MotionWatchdogConfig();
    clock = _timelineNow;
    onCap = null;
  }

  void _onTimings(List<FrameTiming> timings) {
    final now = clock();
    // A still animation doesn't move, so it can't be what makes frames slow.
    final live = [
      for (final group in _groups.values)
        if (group.members.isNotEmpty) group..sample(now),
    ]..removeWhere((group) => group.record.cap == MotionMode.still);
    final limit = slowFrameLimit(fallbackHz: config.fallbackRefreshRate, factor: config.slowFrameFactor, floor: config.minSlowFrame);
    for (final timing in timings) {
      _judging.count(live, timing, slow: frameCost(timing) > limit);
    }
    for (final group in live) {
      if (group.record.counted >= config.minFrames) _judge(group);
    }
  }

  void _judge(MotionWatchGroup group) {
    final record = group.record;
    final blamed = _judging.blame(group);
    record.clearCounts();
    if (!blamed) return;
    record.cuts++;
    _setCap(group, record.cap == MotionMode.full ? MotionMode.reduced : MotionMode.still);
    final wait = config.recoverAfter * math.pow(2, record.cuts - 1);
    _schedule(group, wait > config.maxRecoverAfter ? config.maxRecoverAfter : wait);
  }

  void _schedule(MotionWatchGroup group, Duration wait) {
    final record = group.record
      ..recover?.cancel()
      ..recoverWait = wait;
    record.recover = Timer(wait, () => _raise(group));
  }

  void _raise(MotionWatchGroup group) {
    final record = group.record;
    _setCap(group, record.cap == MotionMode.still ? MotionMode.reduced : MotionMode.full);
    if (record.cap != MotionMode.full) _schedule(group, config.recoverAfter);
  }

  void _setCap(MotionWatchGroup group, MotionMode cap) {
    group.record.cap = cap;
    group.capMotion(cap);
    onCap?.call(group, cap);
  }
}
