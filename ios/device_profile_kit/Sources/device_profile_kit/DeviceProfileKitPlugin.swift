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
    // UIKit is read here on main; the disk and network lookups can block briefly, so the rest runs off it.
    switch call.method {
    case DeviceProfileKeys.specsMethod:
      let main = UIKitReader.read()
      DispatchQueue.global(qos: .userInitiated).async {
        let specs = SpecsReader.read(main: main)
        DispatchQueue.main.async { result(specs) }
      }
    case DeviceProfileKeys.refreshMethod:
      let main = UIKitReader.battery()
      DispatchQueue.global(qos: .utility).async {
        let specs = SpecsReader.refresh(main: main)
        DispatchQueue.main.async { result(specs) }
      }
    case DeviceProfileKeys.watchGroupsMethod:
      let keys = (call.arguments as? [Any])?.compactMap { $0 as? String } ?? []
      signals.watchGroups(Set(keys))
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  public func detachFromEngine(for registrar: FlutterPluginRegistrar) {
    signals.stop()
  }
}
