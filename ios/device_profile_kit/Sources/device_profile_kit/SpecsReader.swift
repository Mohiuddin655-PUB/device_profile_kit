import Foundation
import UIKit
import os

// Each value is read on its own so one failure still returns everything else.
enum SpecsReader {
  /// Everything but the UIKit values, which the caller reads on main and passes in [main].
  static func read(main: [String: Any]) -> [String: Any] {
    let process = ProcessInfo.processInfo
    var specs: [String: Any] = [
      DeviceProfileKeys.platform: DeviceProfileKeys.platformIos,
      DeviceProfileKeys.sdkInt: process.operatingSystemVersion.majorVersion,
      DeviceProfileKeys.model: machineId(),
      DeviceProfileKeys.totalRamBytes: Int64(clamping: process.physicalMemory),
      DeviceProfileKeys.cpuCores: process.activeProcessorCount,
      // iOS exposes no clock speed or media class; 0 tells Dart they are unknown.
      DeviceProfileKeys.cpuMaxFreqMhz: 0,
      DeviceProfileKeys.mediaPerformanceClass: 0,
      DeviceProfileKeys.is64Bit: MemoryLayout<Int>.size == 8,
      DeviceProfileKeys.isEmulator: isSimulator,
    ]
    // The first frame waits for specs, so the network isn't waited for: the real value follows
    // through the signals stream as soon as a path arrives.
    specs[DeviceProfileKeys.networkType] = DeviceProfileKeys.networkUnknown
    specs.merge(refresh(main: main)) { _, new in new }
    return specs
  }

  /// Only what can change while the app runs, so a resume costs a few cheap reads.
  static func refresh(main: [String: Any]) -> [String: Any] {
    let process = ProcessInfo.processInfo
    var specs = main
    specs[DeviceProfileKeys.powerSave] = process.isLowPowerModeEnabled
    specs[DeviceProfileKeys.thermal] = thermalLevel(process.thermalState)
    specs[DeviceProfileKeys.availableRamBytes] = Int64(clamping: os_proc_available_memory())
    let disk = diskBytes()
    if let total = disk.total { specs[DeviceProfileKeys.totalDiskBytes] = total }
    if let free = disk.free { specs[DeviceProfileKeys.freeDiskBytes] = free }
    specs[DeviceProfileKeys.cellularGeneration] = RadioReader.generation()
    // No path yet: the keys are left out so Dart keeps what it has, and the path follows as a signal.
    if let network = NetworkWatcher.shared.latestOrRequest() {
      specs.merge(network) { _, new in new }
    }
    return specs
  }

  private static var isSimulator: Bool {
    #if targetEnvironment(simulator)
      return true
    #else
      return false
    #endif
  }

  static func thermalLevel(_ state: ProcessInfo.ThermalState) -> Int {
    switch state {
    case .nominal: return 0
    case .fair: return 1
    case .serious: return 2
    case .critical: return 3
    @unknown default: return 0
    }
  }

  // The hardware id (such as iPhone15,2) says more than UIDevice's generic "iPhone".
  private static func machineId() -> String {
    // The simulator's utsname is the Mac's CPU; the simulated model comes from its environment.
    if let simulated = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] { return simulated }
    var info = utsname()
    uname(&info)
    return withUnsafeBytes(of: &info.machine) { buffer in
      String(decoding: buffer.prefix { $0 != 0 }, as: UTF8.self)
    }
  }

  // Declared in PrivacyInfo.xcprivacy under reason E174.1 (sizing caches).
  private static func diskBytes() -> (total: Int64?, free: Int64?) {
    let url = URL(fileURLWithPath: NSHomeDirectory())
    let keys: Set<URLResourceKey> = [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey]
    guard let values = try? url.resourceValues(forKeys: keys) else { return (nil, nil) }
    return (values.volumeTotalCapacity.map { Int64($0) }, values.volumeAvailableCapacityForImportantUsage)
  }
}
