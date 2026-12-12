import 'dart:async';

import 'package:flutter/foundation.dart';

import 'device_enums.dart';
import 'device_profile_channel.dart';
import 'device_profile_delegate.dart';
import 'device_profile_engine.dart';
import 'device_profile_policy.dart';
import 'device_profile_state.dart';
import 'device_tier_rules.dart';
import 'jank_monitor.dart';
import 'motion_rules.dart';
import 'motion_watchdog.dart';
import 'budget/device_budget.dart';
import 'budget/device_load.dart';
import 'presets/media_preset.dart';
import 'presets/network_preset.dart';
import 'rules/device_override.dart';
import 'rules/device_resolver.dart';
import 'rules/device_rule.dart';
import 'signal_demand.dart';

/// The app's one entry point: `DeviceProfile.i`.
///
/// Until [init] finishes it holds a mid-tier snapshot, so reads are always safe.
/// Shortcut reads (`tier`, `motion`, `imageCacheBytes`…) are in `DeviceProfileReads`.
class DeviceProfile implements ValueListenable<DeviceProfileState> {
  DeviceProfile._();

  /// The single instance.
  static final DeviceProfile i = DeviceProfile._();

  // Neither is ever disposed: the instance lives as long as the app, and
  // listeners must survive a dispose and a later init.
  final _StateNotifier _state = _StateNotifier();
  final StreamController<void> _memoryPressure = StreamController<void>.broadcast();
  DeviceProfileEngine? _engine;
  Future<void>? _starting;
  DeviceOverride? _override;
  MotionRules _motionRules = const MotionRules();
  MediaPreset _media = const MediaPreset();
  NetworkPreset _network = const NetworkPreset();
  final Map<String, DeviceResolver<Object?>> _keys = {};

  /// Reads the device and starts watching it. Calls after the first return
  /// the same future until [dispose]. Needs the Flutter binding initialised.
  ///
  /// [featureRules] replace the default flag of each feature they name;
  /// [keys] replace `DeviceKey` defaults by name; [memoryRecovery] is how long
  /// without memory pressure before a memory drop steps back up (null keeps
  /// it for the session); the specs that drift are read again on resume at
  /// most once per [refreshEvery].
  Future<void> init({
    DeviceProfileDelegate delegate = const NoopDeviceProfileDelegate(),
    DeviceTierRules rules = const DeviceTierRules(),
    DeviceProfilePolicy policy = const DeviceProfilePolicy(),
    JankConfig jank = const JankConfig(),
    Duration specsTimeout = const Duration(seconds: 3),
    MotionRules motionRules = const MotionRules(),
    MediaPreset media = const MediaPreset(),
    NetworkPreset network = const NetworkPreset(),
    Map<DeviceFeature, DeviceRule> featureRules = const {},
    Map<String, DeviceResolver<Object?>> keys = const {},
    int maxMemoryDrops = 1,
    Duration? memoryRecovery = const Duration(minutes: 5),
    Duration refreshEvery = const Duration(minutes: 1),
    MotionWatchdogConfig motionWatchdog = const MotionWatchdogConfig(),
    DeviceBudgetPreset budget = const DeviceBudgetPreset(),
  }) {
    DeviceBudget.configure(budget);
    _motionRules = motionRules;
    MotionWatchdog.i
      ..config = motionWatchdog
      ..onCap = (target, cap) => delegate.onMotionCapped(target.watchLabel, target.kind, cap);
    _media = media;
    _network = network;
    _keys.addAll(keys);
    return _starting ??= _start(
      DeviceProfileEngine(
        delegate: delegate,
        rules: rules,
        policy: policy,
        jank: jank,
        specsTimeout: specsTimeout,
        maxMemoryDrops: maxMemoryDrops,
        memoryRecovery: memoryRecovery,
        refreshEvery: refreshEvery,
        featureRules: featureRules,
        override: _override,
        onState: _onState,
        onMemoryPressure: () => _memoryPressure.add(null),
      ),
    );
  }

  Future<void> _start(DeviceProfileEngine engine) {
    _engine = engine;
    // Native keeps the wanted groups across listens, so the order against the stream doesn't matter.
    if (DeviceProfileChannel.isSupported) SignalDemand.i.attach(engine.channel, engine.delegate.onError);
    return engine.start();
  }

  void _onState(DeviceProfileState state) => _state.value = state;

  /// Asks the delegate for its forced tier again, such as after remote config loads.
  void refreshForcedTier() => _engine?.refreshForcedTier();

  /// Reads the specs that drift (free disk, available RAM, battery, network)
  /// again now; resumes do it by themselves at most once per `refreshEvery`.
  Future<void> refreshSpecs() => _engine?.refreshSpecs() ?? Future<void>.value();

  /// The test override in use, if any; set it with `override` and `clearOverride`.
  DeviceOverride? get currentOverride => _override;

  /// Forces [override]'s conditions for testing, or clears them with null.
  /// `override(...)` and `clearOverride()` are the shorter way.
  void setOverride(DeviceOverride? override) {
    _override = override;
    _engine?.setOverride(override);
  }

  /// Replaces `DeviceKey` defaults by name, such as from remote config, and
  /// tells listeners. [replace] drops every earlier replacement first.
  void setKeys(Map<String, DeviceResolver<Object?>> keys, {bool replace = false}) {
    if (replace) _keys.clear();
    _keys.addAll(keys);
    _state.ping();
  }

  /// The replacement registered for the `DeviceKey` named [name], if any.
  DeviceResolver<Object?>? keyResolver(String name) => _keys[name];

  /// Stops every native and frame listener; the last snapshot stays readable,
  /// and a later [init] starts the same live groups again.
  void dispose() {
    SignalDemand.i.detach();
    _engine?.dispose();
    _engine = null;
    _starting = null;
  }

  /// An event on every memory pressure warning from the system, even once the tier has dropped as far as memory
  /// may drop it, so caches can be cleared each time. `DeviceProfileDelegate.onMemoryPressure` gets the same.
  Stream<void> get memoryPressure => _memoryPressure.stream;

  /// Whether [init] was called and [dispose] has not been since.
  bool get isInitialized => _engine != null;

  /// The current snapshot.
  @override
  DeviceProfileState get value => _state.value;

  @override
  void addListener(VoidCallback listener) => _state.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => _state.removeListener(listener);

  /// The value for the current tier; [mid] falls back to [low] when left out.
  T pick<T>({required T low, T? mid, required T high}) => value.pick(low: low, mid: mid, high: high);

  /// Whether [rule] (a `DeviceRule` or a `DeviceKey<bool>`) allows it now.
  bool check(DeviceResolver<bool> rule) => rule.resolve(value);

  /// What [resolver] (a `DeviceValue`, a `DeviceKey` or a preset) gives now.
  T valueOf<T>(DeviceResolver<T> resolver) => resolver.resolve(value);

  /// Media sizes for now, from the [MediaPreset] given to [init].
  MediaBudget get media => _media.resolve(value);

  /// Network sizes for now, from the [NetworkPreset] given to [init].
  NetworkBudget get network => _network.resolve(value);

  /// The rules that give each [MotionClass] its [MotionMode].
  MotionRules get motionRules => _motionRules;

  /// How an animation of [kind] runs right now.
  MotionMode motionFor(MotionClass kind) => _motionRules.modeFor(kind, value);

  /// [duration] for an animation of [kind]: zero when still, shorter when a reduced essential or feedback one.
  Duration motionDurationFor(MotionClass kind, Duration duration) => _motionRules.durationFor(kind, duration, value);
}

// Key replacements change answers without changing the snapshot, so listeners need a nudge. An equal snapshot
// (only drifting specs changed) still replaces the stored one, quietly, so its fresher values stay readable.
class _StateNotifier extends ChangeNotifier implements ValueListenable<DeviceProfileState> {
  DeviceProfileState _value = const DeviceProfileState();

  @override
  DeviceProfileState get value => _value;

  set value(DeviceProfileState next) {
    final changed = next != _value;
    _value = next;
    if (changed) notifyListeners();
  }

  void ping() => notifyListeners();
}
