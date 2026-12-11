import '../device_profile_state.dart';

/// Anything that gives a value for a profile snapshot: a [DeviceRule] gives a
/// bool, a `DeviceValue` a value per tier, a preset its budget.
///
/// Implement it for your own answers; read one with `DeviceProfile.i.valueOf`.
abstract interface class DeviceResolver<T> {
  /// The value under [state].
  T resolve(DeviceProfileState state);
}
