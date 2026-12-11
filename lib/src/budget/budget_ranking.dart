part of 'device_budget.dart';

/// Who keeps their room first: priority 100, then the latest of each group, then the group's rotation turn,
/// then priority, then the most recently started.
List<DeviceBudgetSlot> _rank(List<DeviceBudgetSlot> slots, Map<String, DeviceBudgetSlot> turns) {
  final latest = <String, DeviceBudgetSlot>{};
  for (final slot in slots) {
    final group = slot.load.group;
    if (group == null || slot._touched == 0) continue;
    final best = latest[group];
    if (best == null || slot._touched > best._touched) latest[group] = slot;
  }
  int step(DeviceBudgetSlot slot) {
    if (slot.load.essential) return 3;
    final group = slot.load.group;
    if (group == null) return 0;
    if (identical(latest[group], slot)) return 2;
    if (identical(turns[group], slot)) return 1;
    return 0;
  }

  return [...slots]..sort((a, b) {
    final byStep = step(b).compareTo(step(a));
    if (byStep != 0) return byStep;
    final byPriority = b.load.priority.compareTo(a.load.priority);
    if (byPriority != 0) return byPriority;
    return b._order.compareTo(a._order);
  });
}

/// Passes each rotating group's turn to the skipped member that waited longest.
void _rotate(List<DeviceBudgetSlot> slots, Map<String, DeviceBudgetSlot> turns, int now) {
  final waiting = <String, DeviceBudgetSlot>{};
  for (final slot in slots) {
    final group = slot.load.group;
    if (group == null || slot.load.rotate == null || slot.value != DeviceLoadMode.skipped) continue;
    final next = waiting[group];
    if (next == null || slot._lastTurn < next._lastTurn) waiting[group] = slot;
  }
  turns.removeWhere((group, _) => !waiting.containsKey(group));
  waiting.forEach((group, slot) {
    slot._lastTurn = now;
    turns[group] = slot;
  });
}
