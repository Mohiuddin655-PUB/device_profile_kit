import Flutter
import UIKit

/// Reads device specs and streams live conditions for device_profile_kit.
public class DeviceProfileKitPlugin: NSObject, FlutterPlugin {
  private let signals = SignalsStreamHandler()

  public static func register(with registrar: FlutterPluginRegistrar) {
    let instance = DeviceProfileKitPlugin()
    let channel = FlutterMethodChannel(name: DeviceProfileKeys.methodChannel, binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(instance, channel: channel)
    let events = FlutterEventChannel(name: DeviceProfileKeys.signalsChannel, binaryMessenger: registrar.messenger())
    events.setStreamHandler(instance.signals)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == DeviceProfileKeys.specsMethod else {
      result(FlutterMethodNotImplemented)
      return
    }
    // UIKit is read here on main; the disk lookup can block briefly, so the rest runs off it.
    let reduceMotion = UIAccessibility.isReduceMotionEnabled
    DispatchQueue.global(qos: .userInitiated).async {
      let specs = SpecsReader.read(reduceMotion: reduceMotion)
      DispatchQueue.main.async { result(specs) }
    }
  }

  public func detachFromEngine(for registrar: FlutterPluginRegistrar) {
    signals.stop()
  }
}
