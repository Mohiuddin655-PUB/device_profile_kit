import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'frame_limit.dart';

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
    this.slowFrameFactor = 1,
    this.minSlowFrame = defaultMinSlowFrame,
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

  /// Most jank drops in force at once. Frames are still watched at the cap,
  /// so smooth windows can step a drop back up and a later slump can drop again.
  final int maxDrops;

  /// Refresh rate used when the display does not report one.
  final double fallbackRefreshRate;

  /// Frames are not judged for this long after start, while shaders compile.
  final Duration warmUp;

  /// Smooth windows in a row that step one drop back up; 0 never does.
  final int recoverAfterSmoothWindows;

  /// A frame is slow when its build or raster takes longer than the frame budget times this
  /// (and longer than [minSlowFrame]).
  final double slowFrameFactor;

  /// A frame quicker than this is never slow. One 60 Hz frame by default, so a 90 or 120 Hz
  /// display that still keeps 60 fps doesn't look janky.
  final Duration minSlowFrame;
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
  late final _MetricsObserver _metrics = _MetricsObserver(() => _limit = null);
  int _drops = 0;
  int _active = 0;
  int _frames = 0;
  int _slow = 0;
  int _jankyWindows = 0;
  int _smoothWindows = 0;
  int _quietUntilUs = 0;
  // Read once, and again only after the display's metrics change.
  Duration? _limit;
  bool _running = false;

  /// Drops made this session.
  int get drops => _drops;

  /// Drops in force now, after the ones that stepped back up.
  int get activeDrops => _active;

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

  /// Feeds [timings] as if the engine reported them, so tests can drive the judging.
  @visibleForTesting
  void addTimingsForTest(List<FrameTiming> timings) => _onTimings(timings);

  void _onTimings(List<FrameTiming> timings) {
    if (_clock.elapsedMicroseconds < _quietUntilUs) return;
    // Frames drawn while hidden or covered say nothing about what the user sees.
    final lifecycle = SchedulerBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) {
      _frames = 0;
      _slow = 0;
      return;
    }
    final limit = _limit ??= slowFrameLimit(fallbackHz: config.fallbackRefreshRate, factor: config.slowFrameFactor, floor: config.minSlowFrame);
    for (final timing in timings) {
      _frames++;
      if (frameCost(timing) > limit) _slow++;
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
    if (_jankyWindows >= config.windowsInRow) {
      if (_active < config.maxDrops) return _drop();
      // At the cap: nothing left to cut, but keep counting so a later smooth run can step back up.
      _jankyWindows = 0;
    }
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
    onJank();
    return true;
  }
}

class _MetricsObserver with WidgetsBindingObserver {
  _MetricsObserver(this.onChange);

  final VoidCallback onChange;

  @override
  void didChangeMetrics() => onChange();
}
