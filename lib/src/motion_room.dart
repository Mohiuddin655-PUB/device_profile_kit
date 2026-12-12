import 'package:flutter/foundation.dart';

import 'budget/device_budget.dart';
import 'budget/device_load.dart';
import 'motion_rules.dart';

/// The room a motion takes in the [DeviceBudget] while it may move, and the most motion that room allows.
class MotionRoom {
  /// Creates the room for feature [name] (none when null), telling [onChange] when its share changes.
  MotionRoom(this.name, this.load, this.onChange);

  /// The feature name in the budget; null takes no part.
  final String? name;

  /// Its load, when [name] isn't in the preset.
  final DeviceLoad? load;

  /// Called when the budget gives the held room more or less.
  final VoidCallback onChange;

  DeviceBudgetSlot? _slot;

  /// Takes the room, once.
  void hold() {
    final feature = name;
    if (feature == null || _slot != null) return;
    _slot = DeviceBudget.i.acquire(feature, load: load)..addListener(onChange);
  }

  /// Gives the room back; safe when none is held.
  void drop() {
    _slot
      ?..removeListener(onChange)
      ..release();
    _slot = null;
  }

  /// The most motion the held room allows; full when none is held.
  MotionMode get cap => switch (_slot?.value) {
    DeviceLoadMode.skipped => MotionMode.still,
    DeviceLoadMode.reduced => MotionMode.reduced,
    _ => MotionMode.full,
  };
}
