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

  /// Method that returns only the specs that change while the app runs
  /// (available RAM, free disk, battery, network).
  static const String refreshMethod = 'refresh';

  /// Method that takes a list of `group*` values, starts their live
  /// listeners and stops the others.
  static const String watchGroupsMethod = 'watchGroups';

  /// Live listener group: battery level and charging.
  static const String groupBattery = 'battery';

  /// Live listener group: network type, metered, Data Saver and the link estimate.
  static const String groupNetwork = 'network';

  /// Live listener group: bold text, high contrast and font scale.
  static const String groupAccessibility = 'accessibility';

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

  /// Spec map key and signal type: battery level 0..1 in 5% steps, below 0 when unknown.
  static const String batteryLevel = 'batteryLevel';

  /// Spec map key and signal type: the battery is charging or full on power.
  static const String charging = 'charging';

  /// Spec map key and signal type: one of the `network*` values below.
  static const String networkType = 'networkType';

  /// Spec map key and signal type: the network costs money per byte.
  static const String metered = 'metered';

  /// Spec map key and signal type: Data Saver or Low Data Mode is on.
  static const String dataSaver = 'dataSaver';

  /// Spec map key and signal type: Android's estimate of the network's download speed in kbps, 0 when unknown.
  static const String linkDownKbps = 'linkDownKbps';

  /// Spec map key and signal type: Android's estimate of the network's upload speed in kbps, 0 when unknown.
  static const String linkUpKbps = 'linkUpKbps';

  /// Spec map key and signal type: the cellular radio's generation, one of the `generation*` values below;
  /// iOS only, empty when unknown.
  static const String cellularGeneration = 'cellularGeneration';

  /// Spec map key: the display's highest refresh rate in Hz.
  static const String refreshRate = 'refreshRate';

  /// Spec map key: screen width in logical pixels.
  static const String screenWidth = 'screenWidth';

  /// Spec map key: screen height in logical pixels.
  static const String screenHeight = 'screenHeight';

  /// Spec map key: physical pixels per logical pixel.
  static const String pixelRatio = 'pixelRatio';

  /// Spec map key and signal type: the user asked for bold text.
  static const String boldText = 'boldText';

  /// Spec map key and signal type: the user asked for higher contrast.
  static const String highContrast = 'highContrast';

  /// Spec map key and signal type: the system text scale, 1 by default.
  static const String fontScale = 'fontScale';

  /// Spec map key: Android app standby bucket (10 active … 45 restricted), 0 when unknown.
  static const String standbyBucket = 'standbyBucket';

  /// Spec map key: background work is restricted (Android background
  /// restriction, or iOS Background App Refresh off).
  static const String backgroundRestricted = 'backgroundRestricted';

  /// Signal type: the system is short of memory.
  static const String memoryPressure = 'memoryPressure';

  /// Spec map key: the app runs on an emulator or simulator, not real hardware.
  static const String isEmulator = 'isEmulator';

  /// Signal map key: which condition changed.
  static const String signalType = 'type';

  /// Signal map key: the condition's new value.
  static const String signalValue = 'value';

  /// [platform] value on Android.
  static const String platformAndroid = 'android';

  /// [platform] value on iOS.
  static const String platformIos = 'ios';

  /// [networkType] value: no connection.
  static const String networkNone = 'none';

  /// [networkType] value: Wi-Fi.
  static const String networkWifi = 'wifi';

  /// [networkType] value: mobile data.
  static const String networkCellular = 'cellular';

  /// [networkType] value: wired Ethernet.
  static const String networkEthernet = 'ethernet';

  /// [networkType] value: any other link, such as a VPN or Bluetooth.
  static const String networkOther = 'other';

  /// [cellularGeneration] value: 2G (GPRS, EDGE, CDMA 1x).
  static const String generation2g = '2g';

  /// [cellularGeneration] value: 3G (UMTS, HSPA, EV-DO).
  static const String generation3g = '3g';

  /// [cellularGeneration] value: 4G (LTE).
  static const String generation4g = '4g';

  /// [cellularGeneration] value: 5G (NR).
  static const String generation5g = '5g';
}
