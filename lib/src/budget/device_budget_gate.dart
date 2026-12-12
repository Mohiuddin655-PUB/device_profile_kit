import 'package:flutter/widgets.dart';

import 'budget_seen.dart';
import 'device_budget.dart';
import 'device_load.dart';

/// Holds [feature]'s room in the [DeviceBudget] while it can be seen: mounted, on the current route and not in
/// an offstage subtree (a hidden tab, a covered page kept alive). Shows [child] in full, [reduced] (or [child])
/// when cut back, and [skipped] when there is no room or it can't be seen. Rebuilds only when its mode changes.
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
  DeviceBudgetSlot? _slot;
  bool _seen = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _seen = budgetSeen(context);
    _follow();
  }

  @override
  void didUpdateWidget(DeviceBudgetGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    // DeviceLoad compares by value, so an inline load rebuilt with the same numbers keeps its room.
    if (oldWidget.feature == widget.feature && oldWidget.load == widget.load) return;
    _drop();
    _follow();
  }

  @override
  void dispose() {
    _drop();
    super.dispose();
  }

  // Under another route or in a hidden tab nothing of it shows, so its room goes to what does.
  void _follow() {
    if (!_seen) return _drop();
    _slot ??= DeviceBudget.i.acquire(widget.feature, load: widget.load);
  }

  void _drop() {
    _slot?.release();
    _slot = null;
  }

  @override
  Widget build(BuildContext context) {
    final slot = _slot;
    if (slot == null) return widget.skipped;
    return ValueListenableBuilder<DeviceLoadMode>(
      valueListenable: slot,
      builder: (context, mode, _) => switch (mode) {
        DeviceLoadMode.full => widget.child,
        DeviceLoadMode.reduced => widget.reduced ?? widget.child,
        DeviceLoadMode.skipped => widget.skipped,
      },
    );
  }
}
