import '../../keys/device_profile_keys.dart';
import 'spec_map.dart';

/// Battery level and charging.
class DeviceBattery {
  /// Creates a battery reading; the defaults mean unknown and not charging.
  const DeviceBattery({this.level = -1, this.charging = false});

  /// Reads the battery from a native spec or signal map.
  factory DeviceBattery.fromMap(Map<Object?, Object?> map) =>
      DeviceBattery(level: readDouble(map, DeviceProfileKeys.batteryLevel, fallback: -1), charging: readBool(map, DeviceProfileKeys.charging));

  /// Level 0..1 in 5% steps; below 0 when unknown (simulators, desktops).
  final double level;

  /// Charging, or full while plugged in.
  final bool charging;

  /// Whether the level is known.
  bool get known => level >= 0;

  /// Whether the battery is known, draining and below [threshold] (0..1).
  bool isLow(double threshold) => known && !charging && level < threshold;

  /// A copy with the given fields changed.
  DeviceBattery copyWith({double? level, bool? charging}) => DeviceBattery(level: level ?? this.level, charging: charging ?? this.charging);

  /// The same keys the native side uses.
  Map<String, Object?> toJson() => {DeviceProfileKeys.batteryLevel: level, DeviceProfileKeys.charging: charging};

  @override
  bool operator ==(Object other) => other is DeviceBattery && other.level == level && other.charging == charging;

  @override
  int get hashCode => Object.hash(level, charging);
}
