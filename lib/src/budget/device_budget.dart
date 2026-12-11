import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../device_profile.dart';
import 'device_load.dart';

/// A running feature's hold on the [DeviceBudget]; [release] it when the feature stops.
class DeviceBudgetSlot extends ChangeNotifier implements ValueListenable<DeviceLoadMode> {
  DeviceBudgetSlot._(this.feature, this.load, this._order);

  /// The feature's name.
  final String feature;

  /// What it costs and how much it matters.
  final DeviceLoad load;

  final int _order;
  DeviceLoadMode _mode = DeviceLoadMode.full;
  bool _released = false;

  /// How the feature may run right now.
  @override
  DeviceLoadMode get value => _mode;

  void _set(DeviceLoadMode mode) {
    if (mode == _mode) return;
    _mode = mode;
    notifyListeners();
  }

  /// Gives the room back, so lower features may come back.
  void release() {
    if (_released) return;
    _released = true;
    DeviceBudget.i._release(this);
  }
}

/// Shares the device among the features running at the same time, by percent.
///
/// Each running feature takes its share; when they add up to more than the device can carry, the lowest
/// priority ones run reduced, then are skipped, and come back as soon as there is room again.
class DeviceBudget extends ChangeNotifier {
  DeviceBudget._() {
    DeviceProfile.i.addListener(_share);
  }

  /// The single instance; `DeviceProfile.i.budget` reads the same.
  static final DeviceBudget i = _started = DeviceBudget._();

  // Kept outside the instance, so init can set it without starting the budget an app may never use.
  static DeviceBudgetPreset _pending = const DeviceBudgetPreset();

  /// Sets the preset without starting the budget; it starts on first use.
  static void configure(DeviceBudgetPreset preset) {
    _pending = preset;
    if (_started != null) _started!.preset = preset;
  }

  static DeviceBudget? _started;

  DeviceBudgetPreset _preset = _pending;
  final List<DeviceBudgetSlot> _slots = [];
  int _next = 0;
  double _used = 0;

  /// The features and capacities in use; set by `DeviceProfile.i.init(budget: ...)` or later, such as from remote config.
  DeviceBudgetPreset get preset => _preset;
  set preset(DeviceBudgetPreset preset) {
    _preset = preset;
    _share();
  }

  /// What the device can carry now, in percent of the strongest phone.
  double get capacity => _preset.capacityFor(DeviceProfile.i.value);

  /// Percent taken by the features running now.
  double get used => _used;

  /// Starts [feature] and holds its room until [DeviceBudgetSlot.release]. Its load comes from the preset,
  /// or from [load]; a feature in neither costs nothing and always runs in full.
  DeviceBudgetSlot acquire(String feature, {DeviceLoad? load}) {
    final slot = DeviceBudgetSlot._(feature, load ?? _preset.loads[feature] ?? const DeviceLoad(share: 0, priority: 100), _next++);
    _slots.add(slot);
    // Its first frame already shows the right mode; it has no listeners yet to tell.
    slot._mode = _share()[slot] ?? DeviceLoadMode.full;
    return slot;
  }

  /// How [feature] would run if started now, without taking room; skipped when there is no room.
  DeviceLoadMode wouldRun(String feature, {DeviceLoad? load}) {
    final want = load ?? _preset.loads[feature];
    if (want == null || want.essential) return DeviceLoadMode.full;
    final group = want.group;
    final limit = group == null ? null : _preset.groupLimits[group]?.resolve(DeviceProfile.i.value);
    if (limit != null && _running(group!) >= limit) return DeviceLoadMode.skipped;
    final free = capacity - _usedAbove(want.priority);
    if (want.share <= free) return DeviceLoadMode.full;
    if (want.lightShare > 0 && want.lightShare <= free) return DeviceLoadMode.reduced;
    return DeviceLoadMode.skipped;
  }

  /// The running features and how each runs, for debugging and reports.
  Map<String, String> get report => {for (final slot in _slots) slot.feature: slot.value.name};

  void _release(DeviceBudgetSlot slot) {
    _slots.remove(slot);
    _share();
  }

  int _running(String group) => _slots.where((slot) => slot.load.group == group && slot.value != DeviceLoadMode.skipped).length;

  double _usedAbove(double priority) {
    var used = 0.0;
    for (final slot in _slots) {
      if (slot.load.priority < priority) continue;
      used += switch (slot.value) {
        DeviceLoadMode.full => slot.load.share,
        DeviceLoadMode.reduced => slot.load.lightShare,
        DeviceLoadMode.skipped => 0,
      };
    }
    return used;
  }

  Map<DeviceBudgetSlot, DeviceLoadMode> _share() {
    final order = [..._slots]
      // Highest priority first; between equals, whoever started first keeps its room.
      ..sort((a, b) => a.load.priority != b.load.priority ? b.load.priority.compareTo(a.load.priority) : a._order.compareTo(b._order));
    final cap = capacity;
    var used = 0.0;
    final modes = <DeviceBudgetSlot, DeviceLoadMode>{};
    final state = DeviceProfile.i.value;
    final inGroup = <String, int>{};
    for (final slot in order) {
      final load = slot.load;
      final group = load.group;
      final limit = group == null ? null : _preset.groupLimits[group]?.resolve(state);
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
      modes[slot] = mode;
    }
    _used = used;
    // A gate takes its room while the page builds; its siblings must not rebuild in the middle of that.
    final scheduler = SchedulerBinding.instance;
    if (scheduler.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      scheduler.addPostFrameCallback((_) => _apply(modes));
    } else {
      _apply(modes);
    }
    return modes;
  }

  void _apply(Map<DeviceBudgetSlot, DeviceLoadMode> modes) {
    modes.forEach((slot, mode) {
      if (!slot._released) slot._set(mode);
    });
    notifyListeners();
  }
}
