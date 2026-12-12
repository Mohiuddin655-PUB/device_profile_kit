import 'package:flutter/widgets.dart';

import 'device_budget.dart';
import 'device_load.dart';

/// Holds [feature]'s room in the [DeviceBudget] while it is on screen, and shows [child] in full,
/// [reduced] (or [child]) when cut back, and [skipped] when there is no room. Rebuilds only when its mode changes.
class DeviceBudgetGate extends StatefulWidget {
  /// Creates a gate.
  const DeviceBudgetGate({super.key, required this.feature, required this.child, this.reduced, this.skipped = const SizedBox.shrink(), this.load});

  /// The feature's name in the preset.
  final String feature;

  /// Its load, when it isn't in the preset.
  final DeviceLoad? load;

  /// Shown in full.
  final Widget child;

  /// Shown while reduced; [child] when left out.
  final Widget? reduced;

  /// Shown while skipped.
  final Widget skipped;

  @override
  State<DeviceBudgetGate> createState() => _DeviceBudgetGateState();
}

class _DeviceBudgetGateState extends State<DeviceBudgetGate> {
  late DeviceBudgetSlot _slot = DeviceBudget.i.acquire(widget.feature, load: widget.load);

  @override
  void didUpdateWidget(DeviceBudgetGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    // DeviceLoad compares by value, so an inline load rebuilt with the same numbers keeps its room.
    if (oldWidget.feature == widget.feature && oldWidget.load == widget.load) return;
    _slot.release();
    _slot = DeviceBudget.i.acquire(widget.feature, load: widget.load);
  }

  @override
  void dispose() {
    _slot.release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<DeviceLoadMode>(
      valueListenable: _slot,
      builder: (context, mode, _) => switch (mode) {
        DeviceLoadMode.full => widget.child,
        DeviceLoadMode.reduced => widget.reduced ?? widget.child,
        DeviceLoadMode.skipped => widget.skipped,
      },
    );
  }
}
