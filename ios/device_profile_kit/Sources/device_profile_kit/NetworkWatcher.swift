import Foundation
import Network

// A path monitor runs only while Dart watches the network group; a cancelled monitor can't be
// restarted, so each start makes a new one, and a one-off read uses a short-lived one of its own.
final class NetworkWatcher {
  static let shared = NetworkWatcher()

  private let queue = DispatchQueue(label: "dev.deviceprofilekit.network", qos: .utility)
  private let lock = NSLock()
  private var monitor: NWPathMonitor?
  private var latest: [String: Any]?

  /// Called on main with every new path while watching; set and cleared on main.
  var onChange: (([String: Any]) -> Void)?

  func start() {
    lock.lock()
    defer { lock.unlock() }
    if monitor != nil { return }
    let next = NWPathMonitor()
    next.pathUpdateHandler = { [weak self] path in self?.update(path) }
    next.start(queue: queue)
    monitor = next
  }

  func stop() {
    lock.lock()
    let old = monitor
    monitor = nil
    latest = nil
    lock.unlock()
    old?.cancel()
  }

  /// The current path; waits briefly for a fresh one when not watching, so call it off main.
  func current() -> [String: Any] {
    if let values = snapshot() { return values }
    let once = NWPathMonitor()
    let box = OnePath()
    once.pathUpdateHandler = { path in box.set(NetworkWatcher.values(of: path)) }
    once.start(queue: queue)
    let values = box.wait(seconds: 0.5)
    once.cancel()
    return values ?? [:]
  }

  private func snapshot() -> [String: Any]? {
    lock.lock()
    defer { lock.unlock() }
    return latest
  }

  private func update(_ path: NWPath) {
    let values = NetworkWatcher.values(of: path)
    lock.lock()
    latest = values
    lock.unlock()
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

// The first path of a one-off monitor, handed from its queue to the waiting reader.
private final class OnePath {
  private let lock = NSLock()
  private let ready = DispatchSemaphore(value: 0)
  private var values: [String: Any]?

  func set(_ next: [String: Any]) {
    lock.lock()
    let first = values == nil
    values = next
    lock.unlock()
    if first { ready.signal() }
  }

  func wait(seconds: Double) -> [String: Any]? {
    _ = ready.wait(timeout: .now() + seconds)
    lock.lock()
    defer { lock.unlock() }
    return values
  }
}
