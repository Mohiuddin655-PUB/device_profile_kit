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

/// Gives each slot its mode, best ranked first, and returns the percent they use together. A slot's first
/// mode counts as already told: it shows on the slot's first frame, before it has listeners.
double _share(List<DeviceBudgetSlot> slots, Map<String, DeviceBudgetSlot> turns, DeviceBudgetPreset preset, double cap, DeviceProfileState state) {
  var used = 0.0;
  final inGroup = <String, int>{};
  for (final slot in _rank(slots, turns)) {
    final load = slot.load;
    final group = load.group;
    final limit = group == null ? null : preset.groupLimits[group]?.resolve(state);
    final DeviceLoadMode mode;
    if (!load.essential && limit != null && (inGroup[group] ?? 0) >= limit) {
      // Too many of its kind already run: a lighter version would still hold a decoder.
      mode = DeviceLoadMode.skipped;
    } else if (load.essential || used + load.share <= cap) {
      mode = DeviceLoadMode.full;
      used += load.share;
    } else if (load.lightShare > 0 && used + load.lightShare <= cap) {
      mode = DeviceLoadMode.reduced;
      used += load.lightShare;
    } else {
      mode = DeviceLoadMode.skipped;
    }
    if (group != null && mode != DeviceLoadMode.skipped) inGroup[group] = (inGroup[group] ?? 0) + 1;
    slot._mode = mode;
    slot._told ??= mode;
  }
  return used;
}

int _running(List<DeviceBudgetSlot> slots, String group) => slots.where((slot) => slot.load.group == group && slot._mode != DeviceLoadMode.skipped).length;

/// Percent used by the slots at [priority] or above.
double _usedAbove(List<DeviceBudgetSlot> slots, double priority) {
  var used = 0.0;
  for (final slot in slots) {
    if (slot.load.priority < priority) continue;
    used += switch (slot._mode) {
      DeviceLoadMode.full => slot.load.share,
      DeviceLoadMode.reduced => slot.load.lightShare,
      DeviceLoadMode.skipped => 0,
    };
  }
  return used;
}
