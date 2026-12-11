// Mirrors lib/keys/device_profile_keys.dart; change both together.
enum DeviceProfileKeys {
  static let methodChannel = "dev.deviceprofilekit/device_profile_kit"
  static let signalsChannel = "dev.deviceprofilekit/device_profile_kit/signals"
  static let specsMethod = "specs"

  static let platform = "platform"
  static let sdkInt = "sdkInt"
  static let model = "model"
  static let totalRamBytes = "totalRamBytes"
  static let availableRamBytes = "availableRamBytes"
  static let cpuCores = "cpuCores"
  static let cpuMaxFreqMhz = "cpuMaxFreqMhz"
  static let is64Bit = "is64Bit"
  static let totalDiskBytes = "totalDiskBytes"
  static let freeDiskBytes = "freeDiskBytes"
  static let mediaPerformanceClass = "mediaPerformanceClass"
  static let powerSave = "powerSave"
  static let thermal = "thermal"
  static let reduceMotion = "reduceMotion"
  static let memoryPressure = "memoryPressure"

  static let signalType = "type"
  static let signalValue = "value"

  static let platformIos = "ios"
}
