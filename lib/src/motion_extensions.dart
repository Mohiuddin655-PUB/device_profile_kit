import 'package:flutter/animation.dart';

import 'device_profile.dart';
import 'motion_rules.dart';

/// Durations for implicit animations, sized by `DeviceProfile.i` for a [MotionClass].
extension MotionDuration on Duration {
  /// This duration as [kind] runs now: zero while still, shorter when a reduced essential or feedback one.
  Duration motion(MotionClass kind) => DeviceProfile.i.motionDurationFor(kind, this);
}

/// Curves for implicit animations, calmed when [MotionClass] motion is reduced.
extension MotionCurve on Curve {
  /// This curve while [kind] runs in full; [calm] while it is reduced, if this curve overshoots or bounces,
  /// since a springy curve squeezed into a shorter run looks like a jolt. Still motion has no time, so the
  /// curve doesn't matter there.
  Curve motion(MotionClass kind, {Curve calm = Curves.easeOutCubic}) {
    if (DeviceProfile.i.motionFor(kind) != MotionMode.reduced) return this;
    return isSpringy ? calm : this;
  }

  /// Whether this curve leaves 0..1 or turns back on its way, like elastic and bounce curves.
  bool get isSpringy {
    var last = transform(0);
    // Sampling is enough: every springy built-in curve turns back or overshoots well within 1/32 steps.
    for (var i = 1; i <= 32; i++) {
      final value = transform(i / 32);
      if (value < -0.001 || value > 1.001 || value < last - 0.001) return true;
      last = value;
    }
    return false;
  }
}
