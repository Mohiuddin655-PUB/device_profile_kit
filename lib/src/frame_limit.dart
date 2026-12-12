import 'package:flutter/scheduler.dart';

/// The default least time a frame may take before it counts as slow: one 60 Hz frame.
///
/// A 90 or 120 Hz phone that misses its own short deadline still shows at least 60 fps, as smooth as a healthy
/// 60 Hz phone, so that alone must not cut the tier; on a 60 Hz display the limit is the frame budget, as before.
const Duration defaultMinSlowFrame = Duration(microseconds: 16667);

/// The build or raster time above which a frame counts as slow: the display's frame budget times [factor],
/// but never under [floor]. [fallbackHz] is used when the display reports no refresh rate.
Duration slowFrameLimit({required double fallbackHz, required double factor, required Duration floor}) {
  // Through the binding, so tests can set the display's rate.
  final displays = SchedulerBinding.instance.platformDispatcher.displays;
  final rate = displays.isEmpty ? 0.0 : displays.first.refreshRate;
  final hz = rate > 0 ? rate : fallbackHz;
  final budget = Duration(microseconds: (Duration.microsecondsPerSecond * factor / hz).round());
  return budget > floor ? budget : floor;
}

/// The slower of build and raster: they run on their own threads, so the slower one sets the pace.
Duration frameCost(FrameTiming timing) => timing.buildDuration > timing.rasterDuration ? timing.buildDuration : timing.rasterDuration;
