import UIKit

// isBatteryMonitoringEnabled is one switch for the whole app, shared by every Flutter engine and
// any other plugin. The kit counts its own users and turns it off only when it was the one that
// turned it on and its last user is gone; if it was already on, the kit never turns it off.
// Main thread only, like every UIDevice call.
enum BatteryMonitoring {
  private static var users = 0
  private static var turnedOnByKit = false

  static func acquire() {
    if users == 0 {
      let device = UIDevice.current
      turnedOnByKit = !device.isBatteryMonitoringEnabled
      if turnedOnByKit { device.isBatteryMonitoringEnabled = true }
    }
    users += 1
  }

  static func release() {
    guard users > 0 else { return }
    users -= 1
    if users == 0 && turnedOnByKit {
      UIDevice.current.isBatteryMonitoringEnabled = false
      turnedOnByKit = false
    }
  }
}
