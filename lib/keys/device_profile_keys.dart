/// Channel names, method names and map keys shared with the native code.
///
/// The Kotlin and Swift sides repeat these values; change them together.
abstract final class DeviceProfileKeys {
  /// Method channel that answers [specsMethod].
  static const String methodChannel = 'dev.deviceprofilekit/device_profile_kit';

  /// Event channel that streams live condition changes.
  static const String signalsChannel = 'dev.deviceprofilekit/device_profile_kit/signals';

  /// Method that returns the device's specs as a map.
  static const String specsMethod = 'specs';

  /// Spec map key: `android` or `ios`.
  static const String platform = 'platform';

  /// Spec map key: Android API level, or the iOS major version.
  static const String sdkInt = 'sdkInt';

  /// Spec map key: the hardware model id.
  static const String model = 'model';

  /// Spec map key: total RAM in bytes.
  static const String totalRamBytes = 'totalRamBytes';

  /// Spec map key: RAM still free for the app, in bytes.
  static const String availableRamBytes = 'availableRamBytes';

  /// Spec map key: Android's own low-RAM flag.
  static const String lowRamDevice = 'lowRamDevice';

  /// Spec map key: Java heap limit per app, in MB.
  static const String heapLimitMb = 'heapLimitMb';

  /// Spec map key: number of CPU cores.
  static const String cpuCores = 'cpuCores';

  /// Spec map key: fastest core's max clock in MHz, 0 when unknown.
  static const String cpuMaxFreqMhz = 'cpuMaxFreqMhz';

  /// Spec map key: whether the device runs 64-bit code.
  static const String is64Bit = 'is64Bit';

  /// Spec map key: total disk size in bytes.
  static const String totalDiskBytes = 'totalDiskBytes';

  /// Spec map key: free disk space in bytes.
  static const String freeDiskBytes = 'freeDiskBytes';

  /// Spec map key: Android media performance class, 0 when not declared.
  static const String mediaPerformanceClass = 'mediaPerformanceClass';

  /// Spec map key and signal type: battery saver or Low Power Mode.
  static const String powerSave = 'powerSave';

  /// Spec map key and signal type: thermal level 0 normal, 1 warm, 2 hot, 3 critical.
  static const String thermal = 'thermal';

  /// Spec map key and signal type: system animation duration scale.
  static const String animationScale = 'animationScale';

  /// Spec map key and signal type: the user asked for less motion.
  static const String reduceMotion = 'reduceMotion';

  /// Signal type: the system is short of memory.
  static const String memoryPressure = 'memoryPressure';

  /// Signal map key: which condition changed.
  static const String signalType = 'type';

  /// Signal map key: the condition's new value.
  static const String signalValue = 'value';

  /// [platform] value on Android.
  static const String platformAndroid = 'android';

  /// [platform] value on iOS.
  static const String platformIos = 'ios';
}
