import 'device_enums.dart';
import 'device_specs.dart';

/// Live conditions that change the profile while the app runs.
class DeviceLiveState {
  /// Creates a live state.
  const DeviceLiveState({
    this.thermal = DeviceThermal.normal,
    this.powerSave = false,
    this.reduceMotion = false,
    this.animationScale = 1,
    this.memoryDrops = 0,
    this.jankDrops = 0,
  });

  /// The state as it was when [specs] were read.
  factory DeviceLiveState.fromSpecs(DeviceSpecs specs) => DeviceLiveState(
    thermal: DeviceThermal.fromLevel(specs.thermal),
    powerSave: specs.powerSave,
    reduceMotion: specs.reduceMotion,
    animationScale: specs.animationScale,
  );

  /// Current thermal level.
  final DeviceThermal thermal;

  /// Battery saver or Low Power Mode is on.
  final bool powerSave;

  /// The user asked for less motion.
  final bool reduceMotion;

  /// System animation duration scale.
  final double animationScale;

  /// Tier drops caused by memory pressure (sticky).
  final int memoryDrops;

  /// Tier drops caused by jank (sticky).
  final int jankDrops;

  /// A copy with the given fields changed.
  DeviceLiveState copyWith({DeviceThermal? thermal, bool? powerSave, bool? reduceMotion, double? animationScale, int? memoryDrops, int? jankDrops}) =>
      DeviceLiveState(
        thermal: thermal ?? this.thermal,
        powerSave: powerSave ?? this.powerSave,
        reduceMotion: reduceMotion ?? this.reduceMotion,
        animationScale: animationScale ?? this.animationScale,
        memoryDrops: memoryDrops ?? this.memoryDrops,
        jankDrops: jankDrops ?? this.jankDrops,
      );
}
