import 'budget/device_budget.dart';
import 'device_enums.dart';
import 'device_profile.dart';
import 'device_specs.dart';

/// Shortcuts to the current snapshot's fields, so `DeviceProfile.i.tier` reads
/// like a property.
extension DeviceProfileReads on DeviceProfile {
  /// Shares the device among features running at the same time, by percent.
  DeviceBudget get budget => DeviceBudget.i;

  /// The specs the snapshot was made from.
  DeviceSpecs get specs => value.specs;

  /// The measured (or forced) tier before live drops.
  DeviceTier get baseTier => value.baseTier;

  /// The tier in use.
  DeviceTier get tier => value.tier;

  /// How much motion to use.
  MotionLevel get motion => value.motion;

  /// Whether [feature] may be shown.
  bool allows(DeviceFeature feature) => value.allows(feature);

  /// [duration] as the profile allows it: zero when motion is off.
  Duration motionDuration(Duration duration) => value.motionDuration(duration);

  /// Image memory cache size in bytes.
  int get imageCacheBytes => value.imageCacheBytes;

  /// Image memory cache entry count.
  int get imageCacheCount => value.imageCacheCount;

  /// Disk cache size in bytes.
  int get diskCacheBytes => value.diskCacheBytes;

  /// List preload distance in logical pixels (`cacheExtent`).
  double get listCacheExtent => value.listCacheExtent;

  /// Free disk space is low, so the disk cache was shrunk.
  bool get lowStorage => value.lowStorage;
}
