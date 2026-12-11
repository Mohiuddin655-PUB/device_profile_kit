import 'dart:ui';

import 'package:flutter/scheduler.dart';

/// Settings for [JankMonitor].
class JankConfig {
  /// Creates settings; the defaults suit most apps.
  const JankConfig({
    this.enabled = true,
    this.windowFrames = 120,
    this.slowFrameRatio = 0.25,
    this.windowsInRow = 3,
    this.cooldown = const Duration(seconds: 30),
    this.maxDrops = 2,
    this.fallbackRefreshRate = 60,
  });

  /// Whether jank may drop the tier at all.
  final bool enabled;

  /// Frames per measuring window.
  final int windowFrames;

  /// A window is janky when more than this share of its frames is slow.
  final double slowFrameRatio;

  /// Janky windows in a row needed for one drop.
  final int windowsInRow;

  /// Quiet time after a drop, so the new tier gets a fair chance.
  final Duration cooldown;

  /// Most drops per session.
  final int maxDrops;

  /// Refresh rate used when the display does not report one.
  final double fallbackRefreshRate;
}

/// Watches frame timings and calls [onJank] when frames stay too slow.
class JankMonitor {
  /// Creates a monitor; call [start] to begin.
  JankMonitor({required this.onJank, this.config = const JankConfig()});

  /// Called once per drop.
  final VoidCallback onJank;

  /// Settings.
  final JankConfig config;

  int _drops = 0;
  int _frames = 0;
  int _slow = 0;
  int _jankyWindows = 0;
  DateTime? _quietUntil;
  bool _running = false;

  /// Drops made this session.
  int get drops => _drops;

  /// Starts listening to frame timings.
  void start() {
    if (_running || !config.enabled || config.maxDrops <= 0) return;
    _running = true;
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
  }

  /// Stops listening; safe to call more than once.
  void dispose() {
    if (!_running) return;
    _running = false;
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
  }

  void _onTimings(List<FrameTiming> timings) {
    final quietUntil = _quietUntil;
    if (quietUntil != null && DateTime.now().isBefore(quietUntil)) return;
    final budget = _frameBudget();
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
    if (_jankyWindows < config.windowsInRow) return false;
    _jankyWindows = 0;
    _drops++;
    _quietUntil = DateTime.now().add(config.cooldown);
    if (_drops >= config.maxDrops) dispose();
    onJank();
    return true;
  }

  Duration _frameBudget() {
    final displays = PlatformDispatcher.instance.displays;
    final rate = displays.isEmpty ? 0.0 : displays.first.refreshRate;
    final hz = rate > 0 ? rate : config.fallbackRefreshRate;
    return Duration(microseconds: (Duration.microsecondsPerSecond / hz).round());
  }
}
