import CoreTelephony
import Flutter
import Foundation
import UIKit

// Observers exist only while Dart listens, so an idle app pays nothing. The core ones (the tier
// depends on them) run for the whole listen; each group runs only while Dart wants it.
// Everything here runs on main: stream callbacks, method calls and the observers' queue.
final class SignalsStreamHandler: NSObject, FlutterStreamHandler {
  private static let groups = [DeviceProfileKeys.groupBattery, DeviceProfileKeys.groupNetwork, DeviceProfileKeys.groupAccessibility]

  private var sink: FlutterEventSink?
  private var observers: [NSObjectProtocol] = []
  private var groupObservers: [String: [NSObjectProtocol]] = [:]
  private var lastSent: [String: NSObject] = [:]
  private var networkToken: UUID?

  // Kept across listens, so a call that lands before onListen still applies.
  private var wanted: Set<String> = []

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    stop()
    sink = events
    observers = observeCore()
    // Subscribed for the whole listen: a specs or refresh read that found no path sends it here later.
    networkToken = NetworkWatcher.shared.subscribe { [weak self] values in
      values.forEach { self?.send($0.key, $0.value) }
    }
    applyGroups()
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    stop()
    return nil
  }

  func watchGroups(_ keys: Set<String>) {
    let next = keys.intersection(SignalsStreamHandler.groups)
    if next == wanted { return }
    wanted = next
    if sink != nil { applyGroups() }
  }

  func stop() {
    observers.forEach { NotificationCenter.default.removeObserver($0) }
    observers.removeAll()
    for group in Array(groupObservers.keys) { stopGroup(group) }
    if let token = networkToken { NetworkWatcher.shared.unsubscribe(token) }
    networkToken = nil
    lastSent.removeAll()
    sink = nil
  }

  private func applyGroups() {
    for group in SignalsStreamHandler.groups {
      let on = wanted.contains(group)
      if on && groupObservers[group] == nil {
        // Dart may have moved on through resume refreshes while the group was off.
        lastSent.removeAll()
        groupObservers[group] = startGroup(group)
      } else if !on && groupObservers[group] != nil {
        stopGroup(group)
      }
    }
  }

  private func observeCore() -> [NSObjectProtocol] {
    return [
      observe(ProcessInfo.thermalStateDidChangeNotification) {
        self.send(DeviceProfileKeys.thermal, SpecsReader.thermalLevel(ProcessInfo.processInfo.thermalState))
      },
      observe(.NSProcessInfoPowerStateDidChange) {
        self.send(DeviceProfileKeys.powerSave, ProcessInfo.processInfo.isLowPowerModeEnabled)
      },
      observe(UIApplication.didReceiveMemoryWarningNotification) {
        self.send(DeviceProfileKeys.memoryPressure, true)
      },
      observe(UIAccessibility.reduceMotionStatusDidChangeNotification) {
        self.send(DeviceProfileKeys.reduceMotion, UIAccessibility.isReduceMotionEnabled)
      },
    ]
  }

  // Each group sends its values at once: it may start long after init.
  private func startGroup(_ group: String) -> [NSObjectProtocol] {
    switch group {
    case DeviceProfileKeys.groupBattery:
      BatteryMonitoring.acquire()
      let sendBattery = { UIKitReader.battery().forEach { self.send($0.key, $0.value) } }
      sendBattery()
      return [
        observe(UIDevice.batteryLevelDidChangeNotification, sendBattery),
        observe(UIDevice.batteryStateDidChangeNotification, sendBattery),
      ]
    case DeviceProfileKeys.groupNetwork:
      if let token = networkToken { NetworkWatcher.shared.setWatching(token, true) }
      let sendGeneration = { self.send(DeviceProfileKeys.cellularGeneration, RadioReader.generation()) }
      sendGeneration()
      return [observe(.CTServiceRadioAccessTechnologyDidChange, sendGeneration)]
    case DeviceProfileKeys.groupAccessibility:
      let sendAccessibility = { UIKitReader.accessibility().forEach { self.send($0.key, $0.value) } }
      sendAccessibility()
      return [
        observe(UIAccessibility.boldTextStatusDidChangeNotification, sendAccessibility),
        observe(UIAccessibility.darkerSystemColorsStatusDidChangeNotification, sendAccessibility),
        observe(UIContentSizeCategory.didChangeNotification, sendAccessibility),
      ]
    default:
      return []
    }
  }

  private func stopGroup(_ group: String) {
    groupObservers.removeValue(forKey: group)?.forEach { NotificationCenter.default.removeObserver($0) }
    switch group {
    case DeviceProfileKeys.groupBattery:
      BatteryMonitoring.release()
    case DeviceProfileKeys.groupNetwork:
      if let token = networkToken { NetworkWatcher.shared.setWatching(token, false) }
    default:
      break
    }
  }

  // Thermal and power notifications arrive on background threads; the sink needs main.
  private func observe(_ name: Notification.Name, _ handler: @escaping () -> Void) -> NSObjectProtocol {
    return NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in handler() }
  }

  // Repeats are dropped: one notification may resend values that did not change.
  private func send(_ type: String, _ value: Any) {
    guard let sink = sink else { return }
    if type != DeviceProfileKeys.memoryPressure, let old = lastSent[type], old.isEqual(value) { return }
    if let object = value as? NSObject { lastSent[type] = object }
    sink([DeviceProfileKeys.signalType: type, DeviceProfileKeys.signalValue: value])
  }
}
