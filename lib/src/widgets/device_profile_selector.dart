import 'package:flutter/widgets.dart';

import '../device_profile.dart';
import '../device_profile_state.dart';

/// Rebuilds [builder] only when [select]'s answer changes, not on every
/// profile change (a 5% battery step, a network switch).
///
/// [select] must give a value with a meaningful `==`: a bool, enum, number
/// or one of the kit's budgets.
class DeviceProfileSelector<T> extends StatefulWidget {
  /// Creates a selector.
  const DeviceProfileSelector({super.key, required this.select, required this.builder, this.child});

  /// The part of the snapshot this widget depends on.
  final T Function(DeviceProfileState state) select;

  /// Builds from the selected value; [child] is passed through untouched.
  final Widget Function(BuildContext context, T value, Widget? child) builder;

  /// A subtree that does not depend on the value, built once.
  final Widget? child;

  @override
  State<DeviceProfileSelector<T>> createState() => _DeviceProfileSelectorState<T>();
}

class _DeviceProfileSelectorState<T> extends State<DeviceProfileSelector<T>> {
  late T _value = widget.select(DeviceProfile.i.value);

  @override
  void initState() {
    super.initState();
    DeviceProfile.i.addListener(_onProfile);
  }

  // A parent may pass a new select, such as for another feature.
  @override
  void didUpdateWidget(DeviceProfileSelector<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _value = widget.select(DeviceProfile.i.value);
  }

  @override
  void dispose() {
    DeviceProfile.i.removeListener(_onProfile);
    super.dispose();
  }

  void _onProfile() {
    final next = widget.select(DeviceProfile.i.value);
    if (next == _value) return;
    setState(() => _value = next);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _value, widget.child);
}
