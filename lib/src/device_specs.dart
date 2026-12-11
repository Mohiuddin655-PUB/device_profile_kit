import '../keys/device_profile_keys.dart';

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
  });

  /// Reads specs from the native map; wrong types fall back to defaults.
  factory DeviceSpecs.fromMap(Map<Object?, Object?> map) {
    int readInt(String key) => switch (map[key]) {
      final num value => value.toInt(),
      _ => 0,
    };
    bool readBool(String key, {bool fallback = false}) => switch (map[key]) {
      final bool value => value,
      _ => fallback,
    };
    String readString(String key) => switch (map[key]) {
      final String value => value,
      _ => '',
    };
    final scale = map[DeviceProfileKeys.animationScale];
    return DeviceSpecs(
      platform: readString(DeviceProfileKeys.platform),
      sdkInt: readInt(DeviceProfileKeys.sdkInt),
      model: readString(DeviceProfileKeys.model),
      totalRamBytes: readInt(DeviceProfileKeys.totalRamBytes),
      availableRamBytes: readInt(DeviceProfileKeys.availableRamBytes),
      lowRamDevice: readBool(DeviceProfileKeys.lowRamDevice),
      heapLimitMb: readInt(DeviceProfileKeys.heapLimitMb),
      cpuCores: readInt(DeviceProfileKeys.cpuCores),
      cpuMaxFreqMhz: readInt(DeviceProfileKeys.cpuMaxFreqMhz),
      is64Bit: readBool(DeviceProfileKeys.is64Bit, fallback: true),
      totalDiskBytes: readInt(DeviceProfileKeys.totalDiskBytes),
      freeDiskBytes: readInt(DeviceProfileKeys.freeDiskBytes),
      mediaPerformanceClass: readInt(DeviceProfileKeys.mediaPerformanceClass),
      powerSave: readBool(DeviceProfileKeys.powerSave),
      thermal: readInt(DeviceProfileKeys.thermal),
      animationScale: scale is num ? scale.toDouble() : 1,
      reduceMotion: readBool(DeviceProfileKeys.reduceMotion),
    );
  }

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

  /// Whether these specs came from Android.
  bool get isAndroid => platform == DeviceProfileKeys.platformAndroid;

  /// Whether these specs came from iOS.
  bool get isIos => platform == DeviceProfileKeys.platformIos;

  @override
  String toString() =>
      'DeviceSpecs($platform $model, sdk $sdkInt, ram $totalRamBytes, '
      'cpu $cpuCores x $cpuMaxFreqMhz MHz, mpc $mediaPerformanceClass)';
}
