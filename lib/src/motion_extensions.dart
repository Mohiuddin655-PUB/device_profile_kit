import 'package:flutter/animation.dart';

import 'device_profile.dart';
import 'motion_rules.dart';

/// Durations for implicit animations, delays and loops, sized by `DeviceProfile.i` for a [MotionClass].
///
/// Each reads the profile once, when called: call them in `build` under something that rebuilds on profile changes
/// (`MotionBuilder`, `DeviceProfileSelector`), or a value read once goes stale when the phone turns hot or saving.
extension MotionDuration on Duration {
  /// This duration as a one-off [kind] run takes it now: zero while still, shorter when a reduced essential or
  /// feedback one. For implicit animations (`AnimatedContainer`) and `forward`; never for `repeat`, which can't run
  /// on a zero period (it asserts, and throws in release builds): use [motionLoop] there.
  Duration motion(MotionClass kind) => DeviceProfile.i.motionDurationFor(kind, this);

  /// This period for a [kind] loop: never zero, and not shortened while reduced, since a spinner that spins twice
  /// as fast looks broken. Safe for `AnimationController(duration: d.motionLoop(kind))..repeat()`, but a plain
  /// controller still moves while still: let `attachMotion` (with `repeats: true`) or a `MotionController` rest it.
  Duration motionLoop(MotionClass kind) {
    final rules = DeviceProfile.i.motionRules;
    return rules.controllerDurationForMode(kind, DeviceProfile.i.motionFor(kind), this, loops: true);
  }

  /// This delay or stagger before a [kind] run: zero while still, so a still screen shows its end at once, and
  /// shorter while reduced in step with [motion] durations.
  Duration motionDelay(MotionClass kind) => DeviceProfile.i.motionDurationFor(kind, this);
}

/// Curves for implicit animations, calmed when [MotionClass] motion is reduced.
extension MotionCurve on Curve {
  /// This curve while [kind] runs in full; [calm] while it is reduced, if this curve overshoots or bounces,
  /// since a springy curve squeezed into a shorter run looks like a jolt. Still motion has no time, so the
  /// curve doesn't matter there. Reads the profile once, like `Duration.motion`: rebuild on profile changes.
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
