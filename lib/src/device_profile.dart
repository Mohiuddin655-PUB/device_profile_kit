import 'dart:async';

import 'package:flutter/foundation.dart';

import 'device_enums.dart';
import 'device_profile_channel.dart';
import 'device_profile_delegate.dart';
import 'device_profile_engine.dart';
import 'device_profile_policy.dart';
import 'device_profile_state.dart';
import 'device_state_notifier.dart';
import 'device_tier_rules.dart';
import 'jank_monitor.dart';
import 'motion_rules.dart';
import 'motion_watchdog.dart';
import 'network/network_quality_config.dart';
import 'budget/device_budget.dart';
import 'budget/device_load.dart';
import 'presets/media_preset.dart';
import 'presets/network_preset.dart';
import 'rules/device_override.dart';
import 'rules/device_resolver.dart';
import 'rules/device_rule.dart';
import 'signal_demand.dart';

part 'device_profile_presets.dart';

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
  final DeviceStateNotifier _state = DeviceStateNotifier();
  final StreamController<void> _memoryPressure = StreamController<void>.broadcast();
  DeviceProfileEngine? _engine;
  Future<void>? _starting;
  DeviceOverride? _override;
  MotionRules _motionRules = const MotionRules();
  MediaPreset _media = const MediaPreset();
  // Latched from the first snapshot after each init, so it never moves with live conditions.
  MediaBudget? _sessionMedia;
  NetworkPreset _network = const NetworkPreset();
  final Map<String, DeviceResolver<Object?>> _keys = {};

  /// Reads the device and starts watching it. Needs the Flutter binding initialised.
  ///
  /// A later call before [dispose] applies every argument it gives (keys are added to the earlier ones),
  /// keeps the live drops, tells listeners once and returns the first call's future.
  ///
  /// [featureRules] replace the default flag of each feature they name;
  /// [keys] replace `DeviceKey` defaults by name; [memoryRecovery] is how long
  /// without memory pressure before a memory drop steps back up (null keeps
  /// it for the session); the specs that drift are read again on resume at
  /// most once per [refreshEvery]; [networkQuality] sets the quality levels.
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
    NetworkQualityConfig networkQuality = const NetworkQualityConfig(),
  }) {
    DeviceBudget.configure(budget);
    _motionRules = motionRules;
    MotionWatchdog.i
      ..config = motionWatchdog
      ..onCap = (target, cap) => delegate.onMotionCapped(target.watchLabel, target.kind, cap);
    _media = media;
    _sessionMedia = null;
    _network = network;
    _keys.addAll(keys);
    final running = _engine;
    if (running != null) {
      final before = _state.value;
      running.reconfigure(
        delegate: delegate,
        rules: rules,
        policy: policy,
        jank: jank,
        specsTimeout: specsTimeout,
        maxMemoryDrops: maxMemoryDrops,
        memoryRecovery: memoryRecovery,
        refreshEvery: refreshEvery,
        featureRules: featureRules,
        networkQuality: networkQuality,
      );
      // Presets, keys and motion rules change answers without changing the snapshot; listeners hear once either way.
      if (_state.value == before) _state.ping();
      return _starting!;
    }
    return _starting = _start(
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
        networkQuality: networkQuality,
      ),
    );
  }

  Future<void> _start(DeviceProfileEngine engine) {
    _engine = engine;
    SignalDemand.i.onQuality = engine.requality;
    // Native keeps the wanted groups across listens, so the order against the stream doesn't matter.
    // Through the engine, so a delegate a later init gives gets the errors too.
    if (DeviceProfileChannel.isSupported) SignalDemand.i.attach(engine.channel, (code, error, stack) => engine.delegate.onError(code, error, stack));
    return engine.start();
  }

  void _onState(DeviceProfileState state) {
    _sessionMedia ??= _media.forTier(state.baseTier);
    _state.value = state;
  }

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
    SignalDemand.i
      ..detach()
      ..onQuality = null;
    _engine?.dispose();
    _engine = null;
    _starting = null;
    _sessionMedia = null;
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
}
