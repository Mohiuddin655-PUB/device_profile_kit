part of 'device_budget.dart';

/// Passes each rotating group's turn to the skipped member that waited longest.
void _rotate(List<DeviceBudgetSlot> slots, Map<String, DeviceBudgetSlot> turns, int now) {
  final waiting = <String, DeviceBudgetSlot>{};
  for (final slot in slots) {
    if (slot.load.rotate == null || slot._mode != DeviceLoadMode.skipped) continue;
    for (final group in slot.load.allGroups) {
      final next = waiting[group];
      if (next == null || slot._lastTurn < next._lastTurn) waiting[group] = slot;
    }
  }
  turns.removeWhere((group, _) => !waiting.containsKey(group));
  waiting.forEach((group, slot) {
    slot._lastTurn = now;
    turns[group] = slot;
  });
}

extension _Rotation on DeviceBudget {
  // Runs only while some rotating member waits, at the shortest rotate of those waiting.
  void _keepRotating() {
    Duration? every;
    for (final slot in _slots) {
      final rotate = slot.load.rotate;
      if (rotate == null || slot._mode != DeviceLoadMode.skipped) continue;
      if (every == null || rotate < every) every = rotate;
    }
    if (every == null) {
      _rotation?.cancel();
      _rotation = null;
      _rotationEvery = null;
      return;
    }
    // A shorter rotate that joins later must not wait out a longer timer already running.
    if (_rotation != null && _rotationEvery! <= every) return;
    _rotation?.cancel();
    _rotationEvery = every;
    _rotation = Timer(every, () {
      _rotation = null;
      _rotationEvery = null;
      _settle();
      _rotate(_slots, _turns, _tick());
      _changed();
    });
  }
}
