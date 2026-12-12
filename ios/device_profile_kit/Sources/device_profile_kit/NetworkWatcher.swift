import Foundation
import Network

// One path monitor shared by every Flutter engine's stream handler, so one engine stopping can't
// silence another. It runs while any subscriber watches the network group, or until the first
// path after a read found none. A cancelled monitor can't be restarted, so each run makes a new one.
// Reads never wait for a path: a read before the first one gets nil, and the path follows as a signal.
final class NetworkWatcher {
  static let shared = NetworkWatcher()

  typealias Handler = ([String: Any]) -> Void

  private struct Subscriber {
    var watching: Bool
    let handler: Handler
  }

  // A one-off path older than this is not handed to a handler that subscribes late.
  private static let unclaimedLifetime: TimeInterval = 10

  private let queue = DispatchQueue(label: "dev.deviceprofilekit.network", qos: .utility)
  private let lock = NSLock()
  private var subscribers: [UUID: Subscriber] = [:]
  private var monitor: NWPathMonitor?
  // Only valid while the monitor runs; a stopped monitor's last path goes stale.
  private var latest: [String: Any]?
  private var oneOffPending = false
  // The specs read runs before Dart listens, so its one-off path usually lands with nobody to tell.
  private var unclaimed: (values: [String: Any], at: Date)?

  /// Receives one-off paths, and every path while [setWatching] is on. Handlers run on main.
  func subscribe(_ handler: @escaping Handler) -> UUID {
    let token = UUID()
    lock.lock()
    subscribers[token] = Subscriber(watching: false, handler: handler)
    let pending = unclaimed
    unclaimed = nil
    lock.unlock()
    if let pending = pending, Date().timeIntervalSince(pending.at) < NetworkWatcher.unclaimedLifetime {
      DispatchQueue.main.async { handler(pending.values) }
    }
    return token
  }

  func unsubscribe(_ token: UUID) {
    lock.lock()
    subscribers.removeValue(forKey: token)
    let old = settleLocked()
    lock.unlock()
    old?.cancel()
  }

  func setWatching(_ token: UUID, _ on: Bool) {
    lock.lock()
    subscribers[token]?.watching = on
    var old: NWPathMonitor?
    var known: (handler: Handler, values: [String: Any])?
    if on {
      startLocked()
      // A monitor already running won't repeat its path, and a group sends its values at once.
      if let values = latest, let handler = subscribers[token]?.handler { known = (handler, values) }
    } else {
      old = settleLocked()
    }
    lock.unlock()
    old?.cancel()
    if let known = known { DispatchQueue.main.async { known.handler(known.values) } }
  }

  /// The running monitor's last path, or nil after starting a one-off whose path every subscriber gets.
  func latestOrRequest() -> [String: Any]? {
    lock.lock()
    defer { lock.unlock() }
    if let values = latest { return values }
    oneOffPending = true
    startLocked()
    return nil
  }

  private func startLocked() {
    if monitor != nil { return }
    let next = NWPathMonitor()
    next.pathUpdateHandler = { [weak self, weak next] path in
      guard let self = self, let next = next else { return }
      self.update(path, from: next)
    }
    monitor = next
    next.start(queue: queue)
  }

  // Returns the monitor to cancel, outside the lock, once nobody needs it.
  private func settleLocked() -> NWPathMonitor? {
    if oneOffPending || subscribers.values.contains(where: { $0.watching }) { return nil }
    let old = monitor
    monitor = nil
    latest = nil
    return old
  }

  private func update(_ path: NWPath, from source: NWPathMonitor) {
    let values = NetworkWatcher.values(of: path)
    lock.lock()
    // A path from a monitor already replaced or stopped would overwrite a newer one.
    guard source === monitor else {
      lock.unlock()
      return
    }
    latest = values
    let oneOff = oneOffPending
    oneOffPending = false
    if oneOff { unclaimed = (values, Date()) }
    let targets = subscribers.values.filter { oneOff || $0.watching }.map { $0.handler }
    let old = settleLocked()
    lock.unlock()
    old?.cancel()
    DispatchQueue.main.async { targets.forEach { $0(values) } }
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
