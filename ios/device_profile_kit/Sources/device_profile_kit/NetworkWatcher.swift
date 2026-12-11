import Foundation
import Network

// One path monitor for the plugin's lifetime: it is cheap, and a cancelled monitor can't be restarted.
final class NetworkWatcher {
  static let shared = NetworkWatcher()

  private let monitor = NWPathMonitor()
  private let queue = DispatchQueue(label: "dev.deviceprofilekit.network", qos: .utility)
  private let firstPath = DispatchSemaphore(value: 0)
  private let lock = NSLock()
  private var started = false
  private var latest: [String: Any]?

  /// Called on main with every new path; set and cleared on main.
  var onChange: (([String: Any]) -> Void)?

  func start() {
    lock.lock()
    defer { lock.unlock() }
    if started { return }
    started = true
    monitor.pathUpdateHandler = { [weak self] path in self?.update(path) }
    monitor.start(queue: queue)
  }

  /// The current path; waits briefly for the first one, so call it off main.
  func current() -> [String: Any] {
    start()
    if let values = snapshot() { return values }
    // Pass the signal on, so a second waiter is not left blocked.
    if firstPath.wait(timeout: .now() + 0.5) == .success { firstPath.signal() }
    return snapshot() ?? [:]
  }

  private func snapshot() -> [String: Any]? {
    lock.lock()
    defer { lock.unlock() }
    return latest
  }

  private func update(_ path: NWPath) {
    let values = NetworkWatcher.values(of: path)
    lock.lock()
    let first = latest == nil
    latest = values
    lock.unlock()
    if first { firstPath.signal() }
    DispatchQueue.main.async { [weak self] in self?.onChange?(values) }
  }

  // isExpensive is cellular or a hotspot; isConstrained is Low Data Mode.
  private static func values(of path: NWPath) -> [String: Any] {
    return [
      DeviceProfileKeys.networkType: type(of: path),
      DeviceProfileKeys.metered: path.isExpensive,
      DeviceProfileKeys.dataSaver: path.isConstrained,
    ]
  }

  private static func type(of path: NWPath) -> String {
    guard path.status == .satisfied else { return DeviceProfileKeys.networkNone }
    if path.usesInterfaceType(.wifi) { return DeviceProfileKeys.networkWifi }
    if path.usesInterfaceType(.cellular) { return DeviceProfileKeys.networkCellular }
    if path.usesInterfaceType(.wiredEthernet) { return DeviceProfileKeys.networkEthernet }
    return DeviceProfileKeys.networkOther
  }
}
