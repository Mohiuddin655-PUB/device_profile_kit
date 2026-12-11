import 'package:flutter/foundation.dart';

import 'device_enums.dart';
import 'device_profile_delegate.dart';
import 'device_profile_engine.dart';
import 'device_profile_policy.dart';
import 'device_profile_state.dart';
import 'device_specs.dart';
import 'device_tier_rules.dart';
import 'jank_monitor.dart';
import 'motion_rules.dart';

/// The app's one entry point: `DeviceProfile.i`.
///
/// Until [init] finishes it holds a mid-tier snapshot, so reads are always safe.
class DeviceProfile implements ValueListenable<DeviceProfileState> {
  DeviceProfile._();

  /// The single instance.
  static final DeviceProfile i = DeviceProfile._();

  // Never disposed: the instance lives as long as the app, and listeners
  // must survive a dispose and a later init.
  final ValueNotifier<DeviceProfileState> _state = ValueNotifier<DeviceProfileState>(const DeviceProfileState());
  DeviceProfileEngine? _engine;
  Future<void>? _starting;
  MotionRules _motionRules = const MotionRules();

  /// Reads the device and starts watching it. Calls after the first return
  /// the same future until [dispose]. Needs the Flutter binding initialised.
  Future<void> init({
    DeviceProfileDelegate delegate = const NoopDeviceProfileDelegate(),
    DeviceTierRules rules = const DeviceTierRules(),
    DeviceProfilePolicy policy = const DeviceProfilePolicy(),
    JankConfig jank = const JankConfig(),
    Duration specsTimeout = const Duration(seconds: 3),
    MotionRules motionRules = const MotionRules(),
    int maxMemoryDrops = 1,
  }) {
    _motionRules = motionRules;
    return _starting ??= _start(
      DeviceProfileEngine(
        delegate: delegate,
        rules: rules,
        policy: policy,
        jank: jank,
        specsTimeout: specsTimeout,
        maxMemoryDrops: maxMemoryDrops,
        onState: _onState,
      ),
    );
  }

  Future<void> _start(DeviceProfileEngine engine) {
    _engine = engine;
    return engine.start();
  }

  void _onState(DeviceProfileState state) => _state.value = state;

  /// Asks the delegate for its forced tier again, such as after remote config loads.
  void refreshForcedTier() => _engine?.refreshForcedTier();

  /// Stops every native and frame listener; the last snapshot stays readable.
  void dispose() {
    _engine?.dispose();
    _engine = null;
    _starting = null;
  }

  /// Whether [init] was called and [dispose] has not been since.
  bool get isInitialized => _engine != null;

  /// The current snapshot.
  @override
  DeviceProfileState get value => _state.value;

  @override
  void addListener(VoidCallback listener) => _state.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => _state.removeListener(listener);

  /// The specs the snapshot was made from.
  DeviceSpecs get specs => value.specs;

  /// The measured (or forced) tier before live drops.
  DeviceTier get baseTier => value.baseTier;

  /// The tier in use.
  DeviceTier get tier => value.tier;

  /// How much motion to use.
  MotionLevel get motion => value.motion;

  /// Whether [feature] may be shown.
  bool allows(DeviceFeature feature) => value.allows(feature);

  /// [duration] as the profile allows it: zero when motion is off.
  Duration motionDuration(Duration duration) => value.motionDuration(duration);

  /// The rules that give each [MotionClass] its [MotionMode].
  MotionRules get motionRules => _motionRules;

  /// How an animation of [kind] runs right now.
  MotionMode motionFor(MotionClass kind) => _motionRules.modeFor(kind, value);

  /// [duration] for an animation of [kind]: zero when still, shorter when a reduced essential or feedback one.
  Duration motionDurationFor(MotionClass kind, Duration duration) => _motionRules.durationFor(kind, duration, value);

  /// Image memory cache size in bytes.
  int get imageCacheBytes => value.imageCacheBytes;

  /// Image memory cache entry count.
  int get imageCacheCount => value.imageCacheCount;

  /// Disk cache size in bytes.
  int get diskCacheBytes => value.diskCacheBytes;

  /// List preload distance in logical pixels (`cacheExtent`).
  double get listCacheExtent => value.listCacheExtent;

  /// Free disk space is low, so the disk cache was shrunk.
  bool get lowStorage => value.lowStorage;
}
