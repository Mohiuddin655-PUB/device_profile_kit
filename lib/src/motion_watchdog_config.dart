import 'package:flutter/foundation.dart';

import 'frame_limit.dart';
import 'motion_rules.dart';

// Doc references only.
import 'motion_watchdog.dart' show MotionWatchdog;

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
    this.slowFrameFactor = 1,
    this.minSlowFrame = defaultMinSlowFrame,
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

  /// A frame is slow when its build or raster takes longer than the frame budget times this
  /// (and longer than [minSlowFrame]).
  final double slowFrameFactor;

  /// A frame quicker than this is never slow. One 60 Hz frame by default, so a 90 or 120 Hz
  /// display that still keeps 60 fps doesn't blame anything.
  final Duration minSlowFrame;
}
