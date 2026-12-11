import '../device_enums.dart';
import '../device_live_state.dart';
import '../signals/device_connection.dart';

/// Conditions forced for testing, such as a low-end device on a strong phone.
/// Each field left null keeps the real value.
class DeviceOverride {
  /// Creates an override.
  const DeviceOverride({
    this.tier,
    this.motion,
    this.thermal,
    this.powerSave,
    this.reduceMotion,
    this.batteryLevel,
    this.charging,
    this.connectionType,
    this.metered,
    this.dataSaver,
    this.lowStorage,
  });

  /// The tier in use, exactly: live drops do not move it.
  final DeviceTier? tier;

  /// The motion level, exactly.
  final MotionLevel? motion;

  /// The thermal level.
  final DeviceThermal? thermal;

  /// Battery saver or Low Power Mode.
  final bool? powerSave;

  /// Reduce motion.
  final bool? reduceMotion;

  /// Battery level 0..1.
  final double? batteryLevel;

  /// Charging.
  final bool? charging;

  /// The network type.
  final DeviceConnectionType? connectionType;

  /// A metered network.
  final bool? metered;

  /// Data Saver or Low Data Mode.
  final bool? dataSaver;

  /// Low free disk space.
  final bool? lowStorage;

  /// [live] with the forced conditions applied.
  DeviceLiveState applyTo(DeviceLiveState live) => live.copyWith(
    thermal: thermal,
    powerSave: powerSave,
    reduceMotion: reduceMotion,
    battery: peekBattery(live).copyWith(level: batteryLevel, charging: charging),
    connection: peekConnection(live).copyWith(type: connectionType, metered: metered, dataSaver: dataSaver),
  );
}
