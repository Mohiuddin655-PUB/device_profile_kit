import 'package:flutter/physics.dart';

/// A linear run from [from] to [to] that first holds [from] for [delay], so a delayed `play` stays one run with one
/// `TickerFuture`, as `forward` gives.
class DelayedRunSimulation extends Simulation {
  /// Creates the run; [delay] and [run] in seconds.
  DelayedRunSimulation({required this.from, required this.to, required this.delay, required this.run});

  /// Creates the run from durations.
  DelayedRunSimulation.of({required double from, required double to, required Duration delay, required Duration run})
    : this(from: from, to: to, delay: _seconds(delay), run: _seconds(run));

  static double _seconds(Duration d) => d.inMicroseconds / Duration.microsecondsPerSecond;

  /// The value it holds while waiting, and starts from.
  final double from;

  /// The value it ends on.
  final double to;

  /// Seconds it waits before moving.
  final double delay;

  /// Seconds it moves for.
  final double run;

  double _progress(double time) {
    if (time <= delay) return 0;
    if (run <= 0) return 1;
    final share = (time - delay) / run;
    return share >= 1 ? 1 : share;
  }

  @override
  double x(double time) => from + (to - from) * _progress(time);

  @override
  double dx(double time) {
    final moving = time > delay && time < delay + run && run > 0;
    return moving ? (to - from) / run : 0;
  }

  @override
  bool isDone(double time) => time >= delay + run;
}
