import 'device_enums.dart';
import 'device_profile.dart';
import 'network/network_quality.dart';
import 'rules/device_override.dart';
import 'signals/device_connection.dart';

/// Test overrides: the way to see a low-end, hot or saving device on a strong phone.
///
/// Kept outside the class because a member named `override` there would hide the `@override` annotation.
extension DeviceProfileOverride on DeviceProfile {
  /// Forces conditions, such as `override(tier: DeviceTier.low)`. Fields left
  /// null keep the real value; each call replaces the last override.
  /// Listeners are told, so the whole app redraws as that device would.
  void override({
    DeviceTier? tier,
    MotionLevel? motion,
    DeviceThermal? thermal,
    bool? powerSave,
    bool? reduceMotion,
    double? batteryLevel,
    bool? charging,
    DeviceConnectionType? connectionType,
    bool? metered,
    bool? dataSaver,
    bool? lowStorage,
    NetworkQuality? networkQuality,
  }) => setOverride(
    DeviceOverride(
      tier: tier,
      motion: motion,
      thermal: thermal,
      powerSave: powerSave,
      reduceMotion: reduceMotion,
      batteryLevel: batteryLevel,
      charging: charging,
      connectionType: connectionType,
      metered: metered,
      dataSaver: dataSaver,
      lowStorage: lowStorage,
      networkQuality: networkQuality,
    ),
  );

  /// Removes the override; the real conditions apply again.
  void clearOverride() => setOverride(null);
}
