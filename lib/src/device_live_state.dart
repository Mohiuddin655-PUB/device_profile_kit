import 'device_enums.dart';
import 'device_profile_json.dart';
import 'device_specs.dart';
import 'signal_demand.dart';
import 'signals/device_accessibility.dart';
import 'signals/device_battery.dart';
import 'signals/device_connection.dart';

/// Live conditions that change the profile while the app runs.
///
/// Reading [battery], [connection] or [accessibility] starts that group's
/// native listener for the session; until then the value is the one read at
/// init or on the last resume refresh.
class DeviceLiveState {
  /// Creates a live state.
  const DeviceLiveState({
    this.thermal = DeviceThermal.normal,
    this.powerSave = false,
    this.reduceMotion = false,
    this.animationScale = 1,
    this.memoryDrops = 0,
    this.jankDrops = 0,
    this._battery = const DeviceBattery(),
    this._connection = const DeviceConnection(),
    this._accessibility = const DeviceAccessibility(),
  });

  /// The state as it was when [specs] were read.
  factory DeviceLiveState.fromSpecs(DeviceSpecs specs) => DeviceLiveState(
    thermal: DeviceThermal.fromLevel(specs.thermal),
    powerSave: specs.powerSave,
    reduceMotion: specs.reduceMotion,
    animationScale: specs.animationScale,
    battery: specs.battery,
    connection: specs.connection,
    accessibility: specs.accessibility,
  );

  /// Current thermal level.
  final DeviceThermal thermal;

  /// Battery saver or Low Power Mode is on.
  final bool powerSave;

  /// The user asked for less motion.
  final bool reduceMotion;

  /// System animation duration scale.
  final double animationScale;

  /// Tier drops caused by memory pressure; they step back up after a quiet period.
  final int memoryDrops;

  /// Tier drops caused by jank; they step back up after enough smooth frames.
  final int jankDrops;

  // The kit's own reads (copies, equality, JSON, policy) use these, so only
  // the app's reads count as demand.
  final DeviceBattery _battery;
  final DeviceConnection _connection;
  final DeviceAccessibility _accessibility;

  /// Battery level and charging; reading it keeps them live.
  DeviceBattery get battery {
    SignalDemand.i.auto(DeviceSignalGroup.battery);
    return _battery;
  }

  /// Network type, metered and Data Saver; reading it keeps them live.
  DeviceConnection get connection {
    SignalDemand.i.auto(DeviceSignalGroup.network);
    return _connection;
  }

  /// Bold text, high contrast and font scale; reading it keeps them live.
  DeviceAccessibility get accessibility {
    SignalDemand.i.auto(DeviceSignalGroup.accessibility);
    return _accessibility;
  }

  /// A copy with the given fields changed.
  DeviceLiveState copyWith({
    DeviceThermal? thermal,
    bool? powerSave,
    bool? reduceMotion,
    double? animationScale,
    int? memoryDrops,
    int? jankDrops,
    DeviceBattery? battery,
    DeviceConnection? connection,
    DeviceAccessibility? accessibility,
  }) => DeviceLiveState(
    thermal: thermal ?? this.thermal,
    powerSave: powerSave ?? this.powerSave,
    reduceMotion: reduceMotion ?? this.reduceMotion,
    animationScale: animationScale ?? this.animationScale,
    memoryDrops: memoryDrops ?? this.memoryDrops,
    jankDrops: jankDrops ?? this.jankDrops,
    battery: battery ?? _battery,
    connection: connection ?? _connection,
    accessibility: accessibility ?? _accessibility,
  );

  /// JSON with stable keys, for logs and debug screens.
  Map<String, Object?> toJson() => liveStateToJson(this);

  @override
  bool operator ==(Object other) =>
      other is DeviceLiveState &&
      other.thermal == thermal &&
      other.powerSave == powerSave &&
      other.reduceMotion == reduceMotion &&
      other.animationScale == animationScale &&
      other.memoryDrops == memoryDrops &&
      other.jankDrops == jankDrops &&
      other._battery == _battery &&
      other._connection == _connection &&
      other._accessibility == _accessibility;

  @override
  int get hashCode => Object.hash(thermal, powerSave, reduceMotion, animationScale, memoryDrops, jankDrops, _battery, _connection, _accessibility);
}

/// [live]'s battery without counting as demand; kit code only.
DeviceBattery peekBattery(DeviceLiveState live) => live._battery;

/// [live]'s connection without counting as demand; kit code only.
DeviceConnection peekConnection(DeviceLiveState live) => live._connection;

/// [live]'s accessibility without counting as demand; kit code only.
DeviceAccessibility peekAccessibility(DeviceLiveState live) => live._accessibility;
