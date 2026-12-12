import 'dart:async';
import 'dart:developer' show Timeline;
import 'dart:math' as math;
import 'dart:ui' show FramePhase;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import 'frame_limit.dart';
import 'motion_rules.dart';
import 'motion_watch_record.dart';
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

  final Map<MotionWatchTarget, MotionWatchRecord> _watched = {};
  final FrameBaseline _base = FrameBaseline();
  bool _listening = false;

  /// Starts judging [target], if its class is watched.
  void watch(MotionWatchTarget target) {
    if (!config.enabled || !config.kinds.contains(target.kind)) return;
    final record = _watched[target] = MotionWatchRecord();
    if (target.isAnimating) record.started(clock());
    if (_listening) return;
    _listening = true;
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
  }

  /// Stops judging [target], such as when it is disposed.
  void unwatch(MotionWatchTarget target) {
    _watched.remove(target)?.recover?.cancel();
    if (_watched.isNotEmpty || !_listening) return;
    _listening = false;
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
  }

  /// Tells the watchdog the moment [target] starts or stops moving, so frames are matched to it exactly.
  /// Targets that don't call it are checked when frame timings arrive, which is later and so counts fewer frames.
  void markRunning(MotionWatchTarget target, {required bool running}) {
    final record = _watched[target];
    if (record == null) return;
    running ? record.started(clock()) : record.stopped(clock());
  }

  /// The animations cut back right now, by label, for debugging.
  Map<String, String> get report => {
    for (final entry in _watched.entries)
      if (entry.value.cap != MotionMode.full) entry.key.watchLabel: entry.value.cap.name,
  };

  /// Feeds [timings] as if the engine reported them, so tests can drive the judging.
  @visibleForTesting
  void addTimingsForTest(List<FrameTiming> timings) => _onTimings(timings);

  /// Forgets every watched animation, the baseline, the clock and the callbacks, so tests start clean.
  @visibleForTesting
  void resetForTest() {
    for (final record in _watched.values) {
      record.recover?.cancel();
    }
    _watched.clear();
    _base.clear();
    if (_listening) SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    _listening = false;
    config = const MotionWatchdogConfig();
    clock = _timelineNow;
    onCap = null;
  }

  void _onTimings(List<FrameTiming> timings) {
    final now = clock();
    for (final MapEntry(key: target, value: record) in _watched.entries) {
      target.isAnimating ? record.started(now) : record.stopped(now);
    }
    // A still animation doesn't move, so it can't be what makes frames slow.
    final live = [
      for (final entry in _watched.entries)
        if (entry.value.cap != MotionMode.still) entry,
    ];
    final limit = slowFrameLimit(fallbackHz: config.fallbackRefreshRate, factor: config.slowFrameFactor, floor: config.minSlowFrame);
    for (final timing in timings) {
      _count(live, timing, frameCost(timing) > limit);
    }
    for (final MapEntry(key: target, value: record) in live) {
      if (record.counted >= config.minFrames) _judge(target, record);
    }
  }

  void _count(List<MapEntry<MotionWatchTarget, MotionWatchRecord>> live, FrameTiming timing, bool slow) {
    final from = timing.timestampInMicroseconds(FramePhase.vsyncStart);
    final to = timing.timestampInMicroseconds(FramePhase.rasterFinish);
    final through = [
      for (final entry in live)
        if (entry.value.covers(from, to)) entry,
    ];
    // One that started or stopped inside the frame may have caused it, so then the frame is nobody's alone.
    final touched = live.where((entry) => entry.value.touches(from, to)).length;
    if (touched == 0) return _base.add(slow: slow);
    for (final MapEntry(key: target, value: record) in through) {
      record.addFrame(slow: slow, alone: touched == 1);
      for (final other in through) {
        if (!identical(other.key, target)) record.partners.add(other.key);
      }
    }
    if (through.isEmpty) return;
    for (final entry in live) {
      if (!entry.value.touches(from, to)) entry.value.addWithout(slow: slow);
    }
  }

  bool _heavy(int slow, int frames) {
    if (frames == 0) return false;
    final ratio = slow / frames;
    return ratio > config.slowFrameRatio && ratio > _base.ratio * config.baselineFactor;
  }

  bool _blame(MotionWatchTarget target, MotionWatchRecord record) {
    // Enough frames to trust one side of the split between alone, together and without it.
    final enough = math.max(1, config.minFrames ~/ 4);
    if (record.soloFrames >= enough) return _heavy(record.soloSlow, record.soloFrames);
    if (!_heavy(record.soloSlow + record.sharedSlow, record.counted)) return false;
    if (record.withoutFrames >= enough) return !_heavy(record.withoutSlow, record.withoutFrames);
    return identical(_suspect(target, record), target);
  }

  // Of animations that always ran together, the heaviest kind is cut first, then the one started last.
  MotionWatchTarget _suspect(MotionWatchTarget target, MotionWatchRecord record) {
    var best = target;
    var bestRecord = record;
    for (final partner in record.partners) {
      final other = _watched[partner];
      if (other == null || other.cap == MotionMode.still) continue;
      final heavier = partner.kind.index - best.kind.index;
      if (heavier > 0 || (heavier == 0 && other.lastStart > bestRecord.lastStart)) {
        best = partner;
        bestRecord = other;
      }
    }
    return best;
  }

  void _judge(MotionWatchTarget target, MotionWatchRecord record) {
    final blamed = _blame(target, record);
    record.clearCounts();
    if (!blamed) return;
    record.cuts++;
    _setCap(target, record, record.cap == MotionMode.full ? MotionMode.reduced : MotionMode.still);
    final wait = config.recoverAfter * math.pow(2, record.cuts - 1);
    final capped = wait > config.maxRecoverAfter ? config.maxRecoverAfter : wait;
    record.recover?.cancel();
    record.recover = Timer(capped, () => _raise(target));
  }

  void _raise(MotionWatchTarget target) {
    final record = _watched[target];
    if (record == null) return;
    _setCap(target, record, record.cap == MotionMode.still ? MotionMode.reduced : MotionMode.full);
    if (record.cap != MotionMode.full) record.recover = Timer(config.recoverAfter, () => _raise(target));
  }

  void _setCap(MotionWatchTarget target, MotionWatchRecord record, MotionMode cap) {
    record.cap = cap;
    target.capMotion(cap);
    onCap?.call(target, cap);
  }
}
