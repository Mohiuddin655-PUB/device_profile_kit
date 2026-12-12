import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../device_profile.dart';
import '../device_profile_state.dart';
import 'device_load.dart';

part 'budget_ranking.dart';
part 'budget_rotation.dart';
part 'device_budget_slot.dart';

/// Shares the device among the features running at the same time, by percent.
///
/// Each running feature takes its share; when they add up to more than the device can carry, the lowest
/// priority ones run reduced, then are skipped, and come back as soon as there is room again.
///
/// Changes are shared out at most once per frame: [DeviceBudgetSlot.value], [used], [report] and [wouldRun]
/// are always current, while listeners hear of a change once, outside any build, layout or paint.
class DeviceBudget extends ChangeNotifier {
  DeviceBudget._() {
    DeviceProfile.i.addListener(_changed);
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
  final Map<String, DeviceBudgetSlot> _turns = {};
  Timer? _rotation;
  Duration? _rotationEvery;
  int _next = 0;
  double _used = 0;
  // A scroll moves many items in one frame; ranking once for all of them, not once per item, keeps it cheap.
  bool _dirty = false;
  bool _queued = false;
  // A flush queued before resetForTest must not reach the next test.
  int _epoch = 0;
  // What listeners last heard, so they hear only of real changes.
  double _toldUsed = 0;
  bool _joined = false;

  /// The features and capacities in use; set by `DeviceProfile.i.init(budget: ...)` or later, such as from remote config.
  DeviceBudgetPreset get preset => _preset;
  set preset(DeviceBudgetPreset preset) {
    _preset = preset;
    _changed();
  }

  /// What the device can carry now, in percent of the strongest phone.
  double get capacity => _preset.capacityFor(DeviceProfile.i.value);

  /// Percent taken by the features running now.
  double get used {
    _settle();
    return _used;
  }

  /// Starts [feature] and holds its room until [DeviceBudgetSlot.release]. Its load comes from the preset,
  /// or from [load]; a feature in neither costs nothing and always runs in full (and asserts in debug, as it is
  /// most likely a typo or a preset that missed it).
  ///
  /// It becomes the latest of its group, playing before the others, unless [latest] is false, such as for an
  /// item that only scrolled into view; call [DeviceBudgetSlot.bump] when the user picks it.
  DeviceBudgetSlot acquire(String feature, {DeviceLoad? load, bool latest = true}) {
    final slot = DeviceBudgetSlot._(feature, _loadFor(feature, load), _tick());
    if (latest) slot._touched = slot._order;
    _slots.add(slot);
    _joined = true;
    // Its first frame still shows the right mode: reading its value shares the room out right then.
    _changed();
    return slot;
  }

  /// How [feature] would run if [acquire]d now with the same [load] and [latest], without taking room;
  /// skipped when there is no room. It is ranked as a slot would be, so a latest one that would push another
  /// member of its group out answers full, as `acquire` would make it.
  DeviceLoadMode wouldRun(String feature, {DeviceLoad? load, bool latest = true}) {
    final want = _loadFor(feature, load);
    if (want.essential) return DeviceLoadMode.full;
    _settle();
    final probe = DeviceBudgetSlot._(feature, want, _next + 1);
    if (latest) probe._touched = probe._order;
    return _plan([..._slots, probe], _turns, _preset, capacity, DeviceProfile.i.value).modes[probe]!;
  }

  DeviceLoad _loadFor(String feature, DeviceLoad? load) {
    final found = load ?? _preset.loads[feature];
    assert(
      found != null,
      'DeviceBudget: "$feature" is not in DeviceBudgetPreset.loads and no load was given, so it would run in full '
      'at no cost. Add it to the preset passed to DeviceProfile.i.init(budget: ...) or pass load:.',
    );
    return found ?? const DeviceLoad(share: 0, priority: 100);
  }

  /// The running features and how each runs, for debugging and reports.
  Map<String, String> get report {
    _settle();
    return {for (final slot in _slots) slot.feature: slot._mode.name};
  }

  /// Releases every slot and goes back to the default preset, so tests start clean.
  @visibleForTesting
  void resetForTest() {
    for (final slot in [..._slots]) {
      slot.release();
    }
    _turns.clear();
    _rotation?.cancel();
    _rotation = null;
    _rotationEvery = null;
    _epoch++;
    _queued = false;
    _dirty = false;
    _used = 0;
    _toldUsed = 0;
    _joined = false;
    configure(const DeviceBudgetPreset());
  }

  int _tick() => ++_next;

  void _release(DeviceBudgetSlot slot) {
    _slots.remove(slot);
    _turns.removeWhere((_, turn) => identical(turn, slot));
    _joined = true;
    _changed();
  }

  void _changed() {
    _dirty = true;
    _queue();
  }

  // Shares the room out now if anything changed since the last time; listeners are told later, in _flush.
  void _settle() {
    if (!_dirty) return;
    // Cleared first, so a change made while sharing (such as a signal starting up) is not lost.
    _dirty = false;
    _used = _share(_slots, _turns, _preset, capacity, DeviceProfile.i.value);
    _keepRotating();
  }

  // A listener's setState in the middle of a build, layout or paint throws, or rebuilds a sibling that
  // already built this frame; so listeners are told only once the frame is done, or between frames.
  void _queue() {
    if (_queued) return;
    _queued = true;
    final epoch = _epoch;
    void run() {
      if (epoch == _epoch) _flush();
    }

    final scheduler = SchedulerBinding.instance;
    if (_between(scheduler.schedulerPhase)) {
      // A microtask, as the caller may be a build outside any frame, such as the first one runApp makes.
      scheduleMicrotask(run);
      // The flush must run before the next frame builds; with nothing to update, no frame is needed.
      if (hasListeners || _slots.isNotEmpty) scheduler.ensureVisualUpdate();
    } else {
      scheduler.addPostFrameCallback((_) => run());
    }
  }

  static bool _between(SchedulerPhase phase) => phase == SchedulerPhase.idle || phase == SchedulerPhase.postFrameCallbacks;

  void _flush() {
    _queued = false;
    if (!_between(SchedulerBinding.instance.schedulerPhase)) {
      _queue();
      return;
    }
    _settle();
    var changed = _joined || _used != _toldUsed;
    _joined = false;
    _toldUsed = _used;
    for (final slot in [..._slots]) {
      if (slot._tell()) changed = true;
    }
    if (changed) notifyListeners();
  }
}
