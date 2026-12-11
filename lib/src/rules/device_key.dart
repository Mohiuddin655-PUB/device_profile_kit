import '../device_profile.dart';
import '../device_profile_state.dart';
import 'device_resolver.dart';

/// A named, typed setting with its own default, that the app can replace by
/// name at init or later (such as from remote config):
///
/// ```dart
/// const pageSize = DeviceKey<int>('page_size', DeviceValue(low: 20, mid: 40, high: 80));
/// const wallpaperVideo = DeviceKey<bool>('chat_wallpaper_video', DeviceRule(minTier: DeviceTier.high));
///
/// DeviceProfile.i.valueOf(pageSize);    // int
/// DeviceProfile.i.check(wallpaperVideo); // bool
/// DeviceProfile.i.setKeys({'page_size': const DeviceValue(low: 10, high: 50)});
/// ```
class DeviceKey<T> implements DeviceResolver<T> {
  /// Creates a key named [name] that resolves to [fallback] until replaced.
  const DeviceKey(this.name, this.fallback);

  /// The name a replacement is registered under.
  final String name;

  /// Used while no replacement is registered, or when one gives the wrong type.
  final DeviceResolver<T> fallback;

  @override
  T resolve(DeviceProfileState state) {
    final replacement = DeviceProfile.i.keyResolver(name);
    if (replacement == null) return fallback.resolve(state);
    // Checked on the answer, not the resolver: a map literal infers
    // DeviceValue<Object?> for a DeviceValue meant as DeviceValue<int>.
    final value = replacement.resolve(state);
    if (value is T) return value;
    assert(false, 'DeviceKey "$name" expects $T but its replacement gave ${value.runtimeType}.');
    return fallback.resolve(state);
  }

  @override
  String toString() => 'DeviceKey<$T>($name)';
}
