import 'package:flutter/widgets.dart';

import 'device_enums.dart';
import 'device_profile.dart';
import 'device_profile_state.dart';

/// Rebuilds [builder] whenever `DeviceProfile.i` changes.
class DeviceProfileBuilder extends StatelessWidget {
  /// Creates a builder.
  const DeviceProfileBuilder({super.key, required this.builder});

  /// Builds from the current snapshot.
  final Widget Function(BuildContext context, DeviceProfileState state) builder;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<DeviceProfileState>(valueListenable: DeviceProfile.i, builder: (context, state, _) => builder(context, state));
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
    return ValueListenableBuilder<DeviceProfileState>(
      valueListenable: DeviceProfile.i,
      // Only the allowed flag decides, so the child keeps its state across other changes.
      builder: (context, state, _) => state.allows(feature) ? child : fallback,
    );
  }
}
