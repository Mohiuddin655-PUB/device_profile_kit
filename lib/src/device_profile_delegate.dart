import 'device_enums.dart';
import 'device_profile_state.dart';
import 'device_specs.dart';

/// Hooks the app gives the kit for work that needs its own packages
/// (remote config, analytics, crash reports). Every method has a no-op default.
abstract class DeviceProfileDelegate {
  /// Creates a delegate.
  const DeviceProfileDelegate();

  /// A tier to use instead of the measured one, such as from remote config;
  /// null keeps the measured tier. Live drops still apply on top.
  DeviceTier? forcedTier(DeviceSpecs specs) => null;

  /// Called whenever the snapshot really changes, and once after `init`.
  void onProfileChanged(DeviceProfileState state, DeviceProfileReason reason) {}

  /// Called when something failed and a fallback was used.
  void onError(String code, Object error, StackTrace stack) {}
}

/// The delegate used when the app gives none.
class NoopDeviceProfileDelegate extends DeviceProfileDelegate {
  /// Creates the no-op delegate.
  const NoopDeviceProfileDelegate();
}
