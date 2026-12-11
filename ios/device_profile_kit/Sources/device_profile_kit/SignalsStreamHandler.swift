import Flutter
import Foundation
import UIKit

// Observers exist only while Dart listens, so an idle app pays nothing.
final class SignalsStreamHandler: NSObject, FlutterStreamHandler {
  private var sink: FlutterEventSink?
  private var observers: [NSObjectProtocol] = []
  private var lastSent: [String: NSObject] = [:]

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    stop()
    sink = events
    observeSystem()
    observeBattery()
    observeAccessibility()
    NetworkWatcher.shared.onChange = { [weak self] values in
      values.forEach { self?.send($0.key, $0.value) }
    }
    NetworkWatcher.shared.start()
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    stop()
    return nil
  }

  func stop() {
    observers.forEach { NotificationCenter.default.removeObserver($0) }
    observers.removeAll()
    NetworkWatcher.shared.onChange = nil
    lastSent.removeAll()
    sink = nil
  }

  private func observeSystem() {
    observe(ProcessInfo.thermalStateDidChangeNotification) {
      self.send(DeviceProfileKeys.thermal, SpecsReader.thermalLevel(ProcessInfo.processInfo.thermalState))
    }
    observe(.NSProcessInfoPowerStateDidChange) {
      self.send(DeviceProfileKeys.powerSave, ProcessInfo.processInfo.isLowPowerModeEnabled)
    }
    observe(UIApplication.didReceiveMemoryWarningNotification) {
      self.send(DeviceProfileKeys.memoryPressure, true)
    }
  }

  private func observeBattery() {
    UIDevice.current.isBatteryMonitoringEnabled = true
    let sendBattery = { UIKitReader.battery().forEach { self.send($0.key, $0.value) } }
    observe(UIDevice.batteryLevelDidChangeNotification, sendBattery)
    observe(UIDevice.batteryStateDidChangeNotification, sendBattery)
  }

  private func observeAccessibility() {
    let sendAccessibility = { UIKitReader.accessibility().forEach { self.send($0.key, $0.value) } }
    observe(UIAccessibility.boldTextStatusDidChangeNotification, sendAccessibility)
    observe(UIAccessibility.darkerSystemColorsStatusDidChangeNotification, sendAccessibility)
    observe(UIContentSizeCategory.didChangeNotification, sendAccessibility)
    observe(UIAccessibility.reduceMotionStatusDidChangeNotification) {
      self.send(DeviceProfileKeys.reduceMotion, UIAccessibility.isReduceMotionEnabled)
    }
  }

  // Thermal and power notifications arrive on background threads; the sink needs main.
  private func observe(_ name: Notification.Name, _ handler: @escaping () -> Void) {
    let token = NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in handler() }
    observers.append(token)
  }

  // Repeats are dropped: one notification may resend values that did not change.
  private func send(_ type: String, _ value: Any) {
    guard let sink = sink else { return }
    if type != DeviceProfileKeys.memoryPressure, let old = lastSent[type], old.isEqual(value) { return }
    if let object = value as? NSObject { lastSent[type] = object }
    sink([DeviceProfileKeys.signalType: type, DeviceProfileKeys.signalValue: value])
  }
}
