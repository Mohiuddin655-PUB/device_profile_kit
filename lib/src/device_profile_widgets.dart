import 'package:flutter/widgets.dart';

import 'device_enums.dart';
import 'device_profile.dart';
import 'device_profile_state.dart';
import 'rules/device_resolver.dart';
import 'widgets/device_profile_selector.dart';

/// Rebuilds [builder] when `DeviceProfile.i` changes; with [select], only when
/// [select]'s answer changes.
class DeviceProfileBuilder extends StatelessWidget {
  /// Creates a builder.
  const DeviceProfileBuilder({super.key, required this.builder, this.select});

  /// Builds from the current snapshot.
  final Widget Function(BuildContext context, DeviceProfileState state) builder;

  /// The part of the snapshot [builder] depends on; every change when left out.
  final Object? Function(DeviceProfileState state)? select;

  @override
  Widget build(BuildContext context) {
    final select = this.select;
    // Without select every notification rebuilds, key replacements included.
    if (select == null) {
      return ValueListenableBuilder<DeviceProfileState>(valueListenable: DeviceProfile.i, builder: (context, state, _) => builder(context, state));
    }
    return DeviceProfileSelector<Object?>(select: select, builder: (context, _, _) => builder(context, DeviceProfile.i.value));
  }
}

/// Shows [child] only while `DeviceProfile.i` allows [feature]; otherwise [fallback].
class DeviceFeatureGate extends StatelessWidget {
  /// Creates a gate.
  const DeviceFeatureGate({super.key, required this.feature, required this.child, this.fallback = const SizedBox.shrink()});

  /// The heavy feature [child] uses.
  final DeviceFeature feature;

  /// Shown while [feature] is allowed.
  final Widget child;

  /// Shown while [feature] is not allowed.
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    // Only the allowed flag decides, so the child keeps its state across other changes.
    return DeviceProfileSelector<bool>(select: (state) => state.allows(feature), builder: (context, allowed, _) => allowed ? child : fallback);
  }
}

/// Shows [child] only while [rule] (a `DeviceRule` or a `DeviceKey<bool>`)
/// allows it; otherwise [fallback].
class DeviceRuleGate extends StatelessWidget {
  /// Creates a gate.
  const DeviceRuleGate({super.key, required this.rule, required this.child, this.fallback = const SizedBox.shrink()});

  /// Decides whether [child] shows.
  final DeviceResolver<bool> rule;

  /// Shown while [rule] allows it.
  final Widget child;

  /// Shown while [rule] does not allow it.
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    return DeviceProfileSelector<bool>(select: rule.resolve, builder: (context, allowed, _) => allowed ? child : fallback);
  }
}
