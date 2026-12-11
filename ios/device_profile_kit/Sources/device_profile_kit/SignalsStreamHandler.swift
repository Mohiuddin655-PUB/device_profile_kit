import Flutter
import Foundation
import UIKit

// Observers exist only while Dart listens, so an idle app pays nothing.
final class SignalsStreamHandler: NSObject, FlutterStreamHandler {
  private var sink: FlutterEventSink?
  private var observers: [NSObjectProtocol] = []

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    stop()
    sink = events
    observe(ProcessInfo.thermalStateDidChangeNotification) {
      self.send(DeviceProfileKeys.thermal, SpecsReader.thermalLevel(ProcessInfo.processInfo.thermalState))
    }
    observe(.NSProcessInfoPowerStateDidChange) {
      self.send(DeviceProfileKeys.powerSave, ProcessInfo.processInfo.isLowPowerModeEnabled)
    }
    observe(UIAccessibility.reduceMotionStatusDidChangeNotification) {
      self.send(DeviceProfileKeys.reduceMotion, UIAccessibility.isReduceMotionEnabled)
    }
    observe(UIApplication.didReceiveMemoryWarningNotification) {
      self.send(DeviceProfileKeys.memoryPressure, true)
    }
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    stop()
    return nil
  }

  func stop() {
    observers.forEach { NotificationCenter.default.removeObserver($0) }
    observers.removeAll()
    sink = nil
  }

  // Thermal and power notifications arrive on background threads; the sink needs main.
  private func observe(_ name: Notification.Name, _ handler: @escaping () -> Void) {
    let token = NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in handler() }
    observers.append(token)
  }

  private func send(_ type: String, _ value: Any) {
    sink?([DeviceProfileKeys.signalType: type, DeviceProfileKeys.signalValue: value])
  }
}
