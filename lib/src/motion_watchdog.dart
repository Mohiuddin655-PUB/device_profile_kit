import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import 'motion_rules.dart';

/// How the [MotionWatchdog] judges a single animation.
class MotionWatchdogConfig {
  /// Creates a config. On only in profile and release builds by default, where frame times are real.
  const MotionWatchdogConfig({
    this.enabled = kProfileMode || kReleaseMode,
    this.kinds = const {MotionClass.decorative, MotionClass.ambient, MotionClass.heavy},
    this.minFrames = 60,
    this.slowFrameRatio = 0.3,
    this.baselineFactor = 2,
    this.recoverAfter = const Duration(minutes: 2),
    this.maxRecoverAfter = const Duration(minutes: 30),
    this.fallbackRefreshRate = 60,
  });

  /// Whether animations are watched at all.
  final bool enabled;

  /// The classes that are watched; essential and feedback motion is left alone by default.
  final Set<MotionClass> kinds;

  /// Frames an animation must run before it is judged.
  final int minFrames;

  /// Share of slow frames while it runs that counts as too heavy.
  final double slowFrameRatio;

  /// It must also be this many times slower than frames with no watched animation running,
  /// so a page that is slow anyway doesn't get its animations blamed.
  final double baselineFactor;

  /// How long a cut-back animation waits before it may try one step more; doubles each time it is cut again.
  final Duration recoverAfter;

  /// The longest wait before trying again.
  final Duration maxRecoverAfter;

  /// Refresh rate used when the display doesn't report one.
  final double fallbackRefreshRate;
}

/// One animation the [MotionWatchdog] can judge and cut back.
abstract interface class MotionWatchTarget {
  /// A name for reports, such as the controller's debug label.
  String get watchLabel;

  /// What the animation is for.
  MotionClass get kind;

  /// Whether it is moving right now.
  bool get isAnimating;

  /// The most motion it may use now; [MotionMode.full] lifts the cap.
  void capMotion(MotionMode cap);
}

class _Watch {
  MotionMode cap = MotionMode.full;
  int frames = 0;
  int slow = 0;
  int cuts = 0;
  Timer? recover;
}

/// Watches frame times while each animation runs, and cuts back only the one that makes frames slow:
/// full to reduced, then to still. It tries again after a while, waiting longer each time it is cut again.
class MotionWatchdog {
  MotionWatchdog._();

  /// The single instance.
  static final MotionWatchdog i = MotionWatchdog._();

  /// The rules in use; set by `DeviceProfile.i.init`.
  MotionWatchdogConfig config = const MotionWatchdogConfig();

  /// Called when an animation is cut back or allowed more again, for logs and reports.
  void Function(MotionWatchTarget target, MotionMode cap)? onCap;

  final Map<MotionWatchTarget, _Watch> _watched = {};
  int _baseFrames = 0;
  int _baseSlow = 0;
  bool _listening = false;
  double _budgetHz = 0;
  Duration _budget = Duration.zero;

  /// Starts judging [target], if its class is watched.
  void watch(MotionWatchTarget target) {
    if (!config.enabled || !config.kinds.contains(target.kind)) return;
    _watched[target] = _Watch();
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

  /// The animations cut back right now, by label, for debugging.
  Map<String, String> get report => {
    for (final entry in _watched.entries)
      if (entry.value.cap != MotionMode.full) entry.key.watchLabel: entry.value.cap.name,
  };

  /// Feeds [timings] as if the engine reported them, so tests can drive the judging.
  @visibleForTesting
  void addTimingsForTest(List<FrameTiming> timings) => _onTimings(timings);

  /// Forgets every watched animation, the baseline and the callbacks, so tests start clean.
  @visibleForTesting
  void resetForTest() {
    for (final watch in _watched.values) {
      watch.recover?.cancel();
    }
    _watched.clear();
    _baseFrames = 0;
    _baseSlow = 0;
    if (_listening) SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    _listening = false;
    config = const MotionWatchdogConfig();
    onCap = null;
  }

  void _onTimings(List<FrameTiming> timings) {
    final running = [
      for (final entry in _watched.entries)
        if (entry.key.isAnimating && entry.value.cap != MotionMode.still) entry,
    ];
    final budget = _frameBudget();
    for (final timing in timings) {
      // Build and raster run on their own threads, so the slower one sets the pace.
      final cost = timing.buildDuration > timing.rasterDuration ? timing.buildDuration : timing.rasterDuration;
      final slow = cost > budget;
      if (running.isEmpty) {
        _countBaseline(slow);
        continue;
      }
      for (final entry in running) {
        entry.value.frames++;
        if (slow) entry.value.slow++;
      }
    }
    for (final entry in running) {
      if (entry.value.frames >= config.minFrames) _judge(entry.key, entry.value);
    }
  }

  void _countBaseline(bool slow) {
    _baseFrames++;
    if (slow) _baseSlow++;
    // Halving keeps the baseline about the recent past.
    if (_baseFrames < 600) return;
    _baseFrames ~/= 2;
    _baseSlow ~/= 2;
  }

  void _judge(MotionWatchTarget target, _Watch watch) {
    final ratio = watch.slow / watch.frames;
    final base = _baseFrames == 0 ? 0.0 : _baseSlow / _baseFrames;
    watch.frames = 0;
    watch.slow = 0;
    if (ratio <= config.slowFrameRatio || ratio <= base * config.baselineFactor) return;
    watch.cuts++;
    _setCap(target, watch, watch.cap == MotionMode.full ? MotionMode.reduced : MotionMode.still);
    final wait = config.recoverAfter * math.pow(2, watch.cuts - 1);
    final capped = wait > config.maxRecoverAfter ? config.maxRecoverAfter : wait;
    watch.recover?.cancel();
    watch.recover = Timer(capped, () => _raise(target));
  }

  void _raise(MotionWatchTarget target) {
    final watch = _watched[target];
    if (watch == null) return;
    _setCap(target, watch, watch.cap == MotionMode.still ? MotionMode.reduced : MotionMode.full);
    if (watch.cap != MotionMode.full) watch.recover = Timer(config.recoverAfter, () => _raise(target));
  }

  void _setCap(MotionWatchTarget target, _Watch watch, MotionMode cap) {
    watch.cap = cap;
    target.capMotion(cap);
    onCap?.call(target, cap);
  }

  Duration _frameBudget() {
    final displays = PlatformDispatcher.instance.displays;
    final rate = displays.isEmpty ? 0.0 : displays.first.refreshRate;
    final hz = rate > 0 ? rate : config.fallbackRefreshRate;
    if (hz != _budgetHz) {
      _budgetHz = hz;
      _budget = Duration(microseconds: (Duration.microsecondsPerSecond / hz).round());
    }
    return _budget;
  }
}
