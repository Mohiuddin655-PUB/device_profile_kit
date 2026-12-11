import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Settings for [JankMonitor].
class JankConfig {
  /// Creates settings; the defaults suit most apps.
  const JankConfig({
    this.enabled = kProfileMode || kReleaseMode,
    this.windowFrames = 120,
    this.slowFrameRatio = 0.25,
    this.windowsInRow = 3,
    this.cooldown = const Duration(seconds: 30),
    this.maxDrops = 2,
    this.fallbackRefreshRate = 60,
    this.warmUp = const Duration(seconds: 5),
    this.recoverAfterSmoothWindows = 10,
  });

  /// Whether jank may drop the tier at all. Off in debug builds by default,
  /// because debug frames are slow on every device.
  final bool enabled;

  /// Frames per measuring window.
  final int windowFrames;

  /// A window is janky when more than this share of its frames is slow.
  final double slowFrameRatio;

  /// Janky windows in a row needed for one drop.
  final int windowsInRow;

  /// Quiet time after a drop, so the new tier gets a fair chance.
  final Duration cooldown;

  /// Most drops per session. A drop steps back up after smooth frames only
  /// while drops are left, so the last one stays for the session.
  final int maxDrops;

  /// Refresh rate used when the display does not report one.
  final double fallbackRefreshRate;

  /// Frames are not judged for this long after start, while shaders compile.
  final Duration warmUp;

  /// Smooth windows in a row that step one drop back up; 0 never does.
  final int recoverAfterSmoothWindows;
}

/// Watches frame timings and calls [onJank] when frames stay too slow, and
/// [onRecover] when they stay smooth again after a drop.
class JankMonitor {
  /// Creates a monitor; call [start] to begin.
  JankMonitor({required this.onJank, this.onRecover, this.config = const JankConfig()});

  /// Called once per drop.
  final VoidCallback onJank;

  /// Called once per drop that steps back up.
  final VoidCallback? onRecover;

  /// Settings.
  final JankConfig config;

  final Stopwatch _clock = Stopwatch();
  late final _MetricsObserver _metrics = _MetricsObserver(() => _budget = null);
  int _drops = 0;
  int _active = 0;
  int _frames = 0;
  int _slow = 0;
  int _jankyWindows = 0;
  int _smoothWindows = 0;
  int _quietUntilUs = 0;
  Duration? _budget;
  bool _running = false;

  /// Drops made this session.
  int get drops => _drops;

  /// Starts listening to frame timings.
  void start() {
    if (_running || !config.enabled || config.maxDrops <= 0) return;
    _running = true;
    _quietUntilUs = config.warmUp.inMicroseconds;
    _clock.start();
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    WidgetsBinding.instance.addObserver(_metrics);
  }

  /// Stops listening; safe to call more than once.
  void dispose() {
    if (!_running) return;
    _running = false;
    _clock.stop();
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    WidgetsBinding.instance.removeObserver(_metrics);
  }

  void _onTimings(List<FrameTiming> timings) {
    if (_clock.elapsedMicroseconds < _quietUntilUs) return;
    // Frames drawn while hidden or covered say nothing about what the user sees.
    final lifecycle = SchedulerBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) {
      _frames = 0;
      _slow = 0;
      return;
    }
    final budget = _budget ??= _frameBudget();
    for (final timing in timings) {
      _frames++;
      // Build and raster run in parallel threads, so the slower one sets the pace.
      final cost = timing.buildDuration > timing.rasterDuration ? timing.buildDuration : timing.rasterDuration;
      if (cost > budget) _slow++;
      // After a drop the rest of this batch belongs to the cooldown.
      if (_frames >= config.windowFrames && _closeWindow()) return;
    }
  }

  bool _closeWindow() {
    final janky = _slow > _frames * config.slowFrameRatio;
    _frames = 0;
    _slow = 0;
    _jankyWindows = janky ? _jankyWindows + 1 : 0;
    _smoothWindows = janky ? 0 : _smoothWindows + 1;
    if (_jankyWindows >= config.windowsInRow) return _drop();
    final recoverAfter = config.recoverAfterSmoothWindows;
    if (_active > 0 && recoverAfter > 0 && _smoothWindows >= recoverAfter) {
      _active--;
      _smoothWindows = 0;
      onRecover?.call();
    }
    return false;
  }

  bool _drop() {
    _jankyWindows = 0;
    _smoothWindows = 0;
    _drops++;
    _active++;
    _quietUntilUs = _clock.elapsedMicroseconds + config.cooldown.inMicroseconds;
    if (_drops >= config.maxDrops) dispose();
    onJank();
    return true;
  }

  // Read once, and again only after the display's metrics change.
  Duration _frameBudget() {
    final displays = PlatformDispatcher.instance.displays;
    final rate = displays.isEmpty ? 0.0 : displays.first.refreshRate;
    final hz = rate > 0 ? rate : config.fallbackRefreshRate;
    return Duration(microseconds: (Duration.microsecondsPerSecond / hz).round());
  }
}

class _MetricsObserver with WidgetsBindingObserver {
  _MetricsObserver(this.onChange);

  final VoidCallback onChange;

  @override
  void didChangeMetrics() => onChange();
}
