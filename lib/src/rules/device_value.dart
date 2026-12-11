import '../device_profile_state.dart';
import 'device_resolver.dart';

/// A value per tier, such as a page size or a particle count.
class DeviceValue<T> implements DeviceResolver<T> {
  /// Creates a value; [mid] falls back to [low], so a two-value call stays on the safe side.
  const DeviceValue({required this.low, this.mid, required this.high});

  /// On [DeviceTier.low].
  final T low;

  /// On [DeviceTier.mid]; [low] when left out.
  final T? mid;

  /// On [DeviceTier.high].
  final T high;

  @override
  T resolve(DeviceProfileState state) => state.pick(low: low, mid: mid, high: high);
}
