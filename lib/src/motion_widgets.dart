import 'package:flutter/widgets.dart';

import 'device_profile.dart';
import 'motion_rules.dart';
import 'widgets/device_profile_selector.dart';

/// Rebuilds [builder] with the current [MotionMode] of [kind], only when that mode changes.
class MotionBuilder extends StatelessWidget {
  /// Creates a builder.
  const MotionBuilder({super.key, required this.kind, required this.builder});

  /// What the animation is for.
  final MotionClass kind;

  /// Builds for the mode, such as fewer particles when reduced.
  final Widget Function(BuildContext context, MotionMode mode) builder;

  @override
  Widget build(BuildContext context) {
    return DeviceProfileSelector<MotionMode>(
      select: (state) => DeviceProfile.i.motionRules.modeFor(kind, state),
      builder: (context, mode, _) => builder(context, mode),
    );
  }
}

/// Shows the animated [child] while [kind] may move; otherwise [still], its resting look.
///
/// Ambient and heavy children paint on their own layer, so their frames don't repaint the page around them.
class MotionGate extends StatelessWidget {
  /// Creates a gate.
  const MotionGate({super.key, required this.kind, required this.child, required this.still, this.reduced});

  /// What the animation is for.
  final MotionClass kind;

  /// The animated version.
  final Widget child;

  /// Shown while [kind] is still.
  final Widget still;

  /// Shown while [kind] is reduced, such as a lighter version; [child] when left out.
  final Widget? reduced;

  @override
  Widget build(BuildContext context) {
    return MotionBuilder(
      kind: kind,
      builder: (context, mode) {
        final shown = switch (mode) {
          MotionMode.still => still,
          MotionMode.reduced => reduced ?? child,
          MotionMode.full => child,
        };
        if (mode == MotionMode.still || kind == MotionClass.essential || kind == MotionClass.feedback) return shown;
        return RepaintBoundary(child: shown);
      },
    );
  }
}
