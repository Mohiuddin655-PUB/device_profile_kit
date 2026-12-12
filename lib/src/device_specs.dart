import 'package:flutter/foundation.dart';

import '../keys/device_profile_keys.dart';
import 'signals/device_accessibility.dart';
import 'signals/device_battery.dart';
import 'signals/device_connection.dart';
import 'signals/device_display.dart';
import 'signals/spec_map.dart';

/// The device's capability, as read once from the native side.
///
/// Every field has a safe default so a missing or odd value never throws.
class DeviceSpecs {
  /// Creates specs; unknown values keep their defaults.
  const DeviceSpecs({
    this.platform = '',
    this.sdkInt = 0,
    this.model = '',
    this.totalRamBytes = 0,
    this.availableRamBytes = 0,
    this.lowRamDevice = false,
    this.heapLimitMb = 0,
    this.cpuCores = 0,
    this.cpuMaxFreqMhz = 0,
    this.is64Bit = true,
    this.totalDiskBytes = 0,
    this.freeDiskBytes = 0,
    this.mediaPerformanceClass = 0,
    this.powerSave = false,
    this.thermal = 0,
    this.animationScale = 1,
    this.reduceMotion = false,
    this.battery = const DeviceBattery(),
    this.connection = const DeviceConnection(),
    this.display = const DeviceDisplay(),
    this.accessibility = const DeviceAccessibility(),
    this.standbyBucket = 0,
    this.backgroundRestricted = false,
    this.isEmulator = false,
  });

  /// Reads specs from the native map; wrong types fall back to defaults.
  factory DeviceSpecs.fromMap(Map<Object?, Object?> map) => DeviceSpecs(
    platform: readString(map, DeviceProfileKeys.platform),
    sdkInt: readInt(map, DeviceProfileKeys.sdkInt),
    model: readString(map, DeviceProfileKeys.model),
    totalRamBytes: readInt(map, DeviceProfileKeys.totalRamBytes),
    availableRamBytes: readInt(map, DeviceProfileKeys.availableRamBytes),
    lowRamDevice: readBool(map, DeviceProfileKeys.lowRamDevice),
    heapLimitMb: readInt(map, DeviceProfileKeys.heapLimitMb),
    cpuCores: readInt(map, DeviceProfileKeys.cpuCores),
    cpuMaxFreqMhz: readInt(map, DeviceProfileKeys.cpuMaxFreqMhz),
    is64Bit: readBool(map, DeviceProfileKeys.is64Bit, fallback: true),
    totalDiskBytes: readInt(map, DeviceProfileKeys.totalDiskBytes),
    freeDiskBytes: readInt(map, DeviceProfileKeys.freeDiskBytes),
    mediaPerformanceClass: readInt(map, DeviceProfileKeys.mediaPerformanceClass),
    powerSave: readBool(map, DeviceProfileKeys.powerSave),
    thermal: readInt(map, DeviceProfileKeys.thermal),
    animationScale: readDouble(map, DeviceProfileKeys.animationScale, fallback: 1),
    reduceMotion: readBool(map, DeviceProfileKeys.reduceMotion),
    battery: DeviceBattery.fromMap(map),
    connection: DeviceConnection.fromMap(map),
    display: DeviceDisplay.fromMap(map),
    accessibility: DeviceAccessibility.fromMap(map),
    standbyBucket: readInt(map, DeviceProfileKeys.standbyBucket),
    backgroundRestricted: readBool(map, DeviceProfileKeys.backgroundRestricted),
    isEmulator: readBool(map, DeviceProfileKeys.isEmulator),
  );

  /// `android`, `ios`, or empty when unknown.
  final String platform;

  /// Android API level, or the iOS major version.
  final int sdkInt;

  /// Hardware model id, such as `Pixel 7` or `iPhone15,2`.
  final String model;

  /// Total RAM in bytes, 0 when unknown.
  final int totalRamBytes;

  /// RAM still free for the app at read time, in bytes.
  final int availableRamBytes;

  /// Android's own low-RAM flag.
  final bool lowRamDevice;

  /// Android Java heap limit per app, in MB; 0 on iOS.
  final int heapLimitMb;

  /// Number of CPU cores.
  final int cpuCores;

  /// Fastest core's max clock in MHz; 0 when unknown (always on iOS).
  final int cpuMaxFreqMhz;

  /// Whether the device runs 64-bit code.
  final bool is64Bit;

  /// Total disk size in bytes.
  final int totalDiskBytes;

  /// Free disk space in bytes.
  final int freeDiskBytes;

  /// Android media performance class (31, 33, 34…); 0 when not declared.
  final int mediaPerformanceClass;

  /// Battery saver or Low Power Mode was on at read time.
  final bool powerSave;

  /// Thermal level at read time: 0 normal, 1 warm, 2 hot, 3 critical.
  final int thermal;

  /// System animation duration scale; 1 when unknown.
  final double animationScale;

  /// The user asked for less motion.
  final bool reduceMotion;

  /// Battery level and charging at read time.
  final DeviceBattery battery;

  /// Network type, metered and Data Saver at read time.
  final DeviceConnection connection;

  /// The built-in display.
  final DeviceDisplay display;

  /// Bold text, high contrast and font scale at read time.
  final DeviceAccessibility accessibility;

  /// Android app standby bucket (10 active, 20 working set, 30 frequent,
  /// 40 rare, 45 restricted); 0 when unknown and always on iOS.
  final int standbyBucket;

  /// Background work is restricted: Android background restriction, or iOS
  /// Background App Refresh off for this app.
  final bool backgroundRestricted;

  /// The app runs on an emulator or simulator, whose speed says little about real phones; the tier ignores it.
  final bool isEmulator;

  /// Whether these specs came from Android.
  bool get isAndroid => platform == DeviceProfileKeys.platformAndroid;

  /// Whether these specs came from iOS.
  bool get isIos => platform == DeviceProfileKeys.platformIos;

  /// A flat map with the native keys; [DeviceSpecs.fromMap] reads it back.
  Map<String, Object?> toJson() => {
    DeviceProfileKeys.platform: platform,
    DeviceProfileKeys.sdkInt: sdkInt,
    DeviceProfileKeys.model: model,
    DeviceProfileKeys.totalRamBytes: totalRamBytes,
    DeviceProfileKeys.availableRamBytes: availableRamBytes,
    DeviceProfileKeys.lowRamDevice: lowRamDevice,
    DeviceProfileKeys.heapLimitMb: heapLimitMb,
    DeviceProfileKeys.cpuCores: cpuCores,
    DeviceProfileKeys.cpuMaxFreqMhz: cpuMaxFreqMhz,
    DeviceProfileKeys.is64Bit: is64Bit,
    DeviceProfileKeys.totalDiskBytes: totalDiskBytes,
    DeviceProfileKeys.freeDiskBytes: freeDiskBytes,
    DeviceProfileKeys.mediaPerformanceClass: mediaPerformanceClass,
    DeviceProfileKeys.powerSave: powerSave,
    DeviceProfileKeys.thermal: thermal,
    DeviceProfileKeys.animationScale: animationScale,
    DeviceProfileKeys.reduceMotion: reduceMotion,
    ...battery.toJson(),
    ...connection.toJson(),
    ...display.toJson(),
    ...accessibility.toJson(),
    DeviceProfileKeys.standbyBucket: standbyBucket,
    DeviceProfileKeys.backgroundRestricted: backgroundRestricted,
    DeviceProfileKeys.isEmulator: isEmulator,
  };

  /// These specs with [fresh] native values laid over them; null when nothing changed.
  DeviceSpecs? merge(Map<Object?, Object?> fresh) {
    if (fresh.isEmpty) return null;
    final old = toJson();
    final merged = <Object?, Object?>{...old, ...fresh};
    return mapEquals<Object?, Object?>(merged, old) ? null : DeviceSpecs.fromMap(merged);
  }

  @override
  String toString() =>
      'DeviceSpecs($platform $model, sdk $sdkInt, ram $totalRamBytes, '
      'cpu $cpuCores x $cpuMaxFreqMhz MHz, mpc $mediaPerformanceClass)';
}
