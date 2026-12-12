part of 'device_budget.dart';

/// Who keeps their room first: priority 100, then the latest of each group, then the group's rotation turn,
/// then priority, then the most recently started.
List<DeviceBudgetSlot> _rank(List<DeviceBudgetSlot> slots, Map<String, DeviceBudgetSlot> turns) {
  final latest = <String, DeviceBudgetSlot>{};
  for (final slot in slots) {
    if (slot._touched == 0) continue;
    for (final group in slot.load.allGroups) {
      final best = latest[group];
      if (best == null || slot._touched > best._touched) latest[group] = slot;
    }
  }
  int step(DeviceBudgetSlot slot) {
    if (slot.load.essential) return 3;
    final groups = slot.load.allGroups;
    if (groups.any((group) => identical(latest[group], slot))) return 2;
    if (groups.any((group) => identical(turns[group], slot))) return 1;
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

/// Each slot's mode, best ranked first, and the percent they use together, without changing any slot; so
/// `wouldRun` can ask about a slot that doesn't exist and get the answer `acquire` would give.
({Map<DeviceBudgetSlot, DeviceLoadMode> modes, double used}) _plan(
  List<DeviceBudgetSlot> slots,
  Map<String, DeviceBudgetSlot> turns,
  DeviceBudgetPreset preset,
  double cap,
  DeviceProfileState state,
) {
  var used = 0.0;
  final modes = <DeviceBudgetSlot, DeviceLoadMode>{};
  final inGroup = <String, int>{};
  final limits = <String, int?>{};
  int? limitOf(String group) => limits.putIfAbsent(group, () => preset.groupLimits[group]?.resolve(state));
  for (final slot in _rank(slots, turns)) {
    final load = slot.load;
    final groups = load.allGroups;
    final DeviceLoadMode mode;
    if (!load.essential && groups.any((group) => (inGroup[group] ?? 0) >= (limitOf(group) ?? double.infinity))) {
      // Too many of one of its kinds already run: a lighter version would still hold a decoder.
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
    if (mode != DeviceLoadMode.skipped) {
      for (final group in groups) {
        inGroup[group] = (inGroup[group] ?? 0) + 1;
      }
    }
    modes[slot] = mode;
  }
  return (modes: modes, used: used);
}

/// Gives each slot its planned mode and returns the percent they use together. A slot's first mode counts as
/// already told: it shows on the slot's first frame, before it has listeners.
double _share(List<DeviceBudgetSlot> slots, Map<String, DeviceBudgetSlot> turns, DeviceBudgetPreset preset, double cap, DeviceProfileState state) {
  final plan = _plan(slots, turns, preset, cap, state);
  plan.modes.forEach((slot, mode) {
    slot._mode = mode;
    slot._told ??= mode;
  });
  return plan.used;
}
