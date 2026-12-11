import UIKit

// UIKit values; every function here must run on main.
enum UIKitReader {
  static func read() -> [String: Any] {
    var values = battery()
    values.merge(display()) { _, new in new }
    values.merge(accessibility()) { _, new in new }
    values[DeviceProfileKeys.reduceMotion] = UIAccessibility.isReduceMotionEnabled
    values[DeviceProfileKeys.backgroundRestricted] = backgroundRestricted()
    return values
  }

  // The level is -1 until monitoring is on (and always on the simulator). Monitoring is put back
  // as it was, so a one-off read doesn't leave it on while the battery group isn't watched.
  static func battery() -> [String: Any] {
    let device = UIDevice.current
    let wasMonitoring = device.isBatteryMonitoringEnabled
    if !wasMonitoring { device.isBatteryMonitoringEnabled = true }
    let level = device.batteryLevel
    let state = device.batteryState
    if !wasMonitoring { device.isBatteryMonitoringEnabled = false }
    return [
      DeviceProfileKeys.batteryLevel: level < 0 ? -1.0 : (Double(level) * 20).rounded() / 20,
      DeviceProfileKeys.charging: state == .charging || state == .full,
    ]
  }

  static func accessibility() -> [String: Any] {
    return [
      DeviceProfileKeys.boldText: UIAccessibility.isBoldTextEnabled,
      DeviceProfileKeys.highContrast: UIAccessibility.isDarkerSystemColorsEnabled,
      DeviceProfileKeys.fontScale: fontScale(UIApplication.shared.preferredContentSizeCategory),
    ]
  }

  // Off or restricted both mean the app gets no background refresh.
  static func backgroundRestricted() -> Bool {
    return UIApplication.shared.backgroundRefreshStatus != .available
  }

  private static func display() -> [String: Any] {
    let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
    guard let screen = scene?.screen else { return [:] }
    return [
      DeviceProfileKeys.refreshRate: Double(screen.maximumFramesPerSecond),
      DeviceProfileKeys.screenWidth: Double(screen.bounds.width),
      DeviceProfileKeys.screenHeight: Double(screen.bounds.height),
      DeviceProfileKeys.pixelRatio: Double(screen.scale),
    ]
  }

  // Body text size of each category over the default Large (17 pt), as Flutter scales it.
  private static func fontScale(_ category: UIContentSizeCategory) -> Double {
    let points: [UIContentSizeCategory: Double] = [
      .extraSmall: 14, .small: 15, .medium: 16, .large: 17, .extraLarge: 19,
      .extraExtraLarge: 21, .extraExtraExtraLarge: 23,
      .accessibilityMedium: 28, .accessibilityLarge: 33, .accessibilityExtraLarge: 40,
      .accessibilityExtraExtraLarge: 47, .accessibilityExtraExtraExtraLarge: 53,
    ]
    return (points[category] ?? 17) / 17
  }
}
