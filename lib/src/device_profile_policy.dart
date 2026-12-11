import 'device_enums.dart';
import 'device_live_state.dart';
import 'device_profile_state.dart';
import 'device_specs.dart';
import 'device_tier_budget.dart';

/// Turns a tier and the live conditions into a [DeviceProfileState].
class DeviceProfilePolicy {
  /// Creates a policy; the defaults suit most apps.
  const DeviceProfilePolicy({
    this.low = DeviceTierBudget.low,
    this.mid = DeviceTierBudget.mid,
    this.high = DeviceTierBudget.high,
    this.lowStorageFreeBytes = 1536 * 1024 * 1024,
    this.lowStorageFreeRatio = 0.05,
    this.lowStorageDiskCacheBytes = 50 * 1024 * 1024,
    this.hotThermalSteps = 1,
    this.criticalThermalSteps = 2,
  });

  /// Budget for [DeviceTier.low].
  final DeviceTierBudget low;

  /// Budget for [DeviceTier.mid].
  final DeviceTierBudget mid;

  /// Budget for [DeviceTier.high].
  final DeviceTierBudget high;

  /// Free disk below this many bytes counts as low storage.
  final int lowStorageFreeBytes;

  /// Free disk below this share of the total counts as low storage.
  final double lowStorageFreeRatio;

  /// Disk cache cap while storage is low.
  final int lowStorageDiskCacheBytes;

  /// Tier steps dropped while the device is hot.
  final int hotThermalSteps;

  /// Tier steps dropped while the device is critical.
  final int criticalThermalSteps;

  /// The budget for [tier].
  DeviceTierBudget budgetFor(DeviceTier tier) => switch (tier) {
    DeviceTier.low => low,
    DeviceTier.mid => mid,
    DeviceTier.high => high,
  };

  /// The snapshot for [baseTier] under [live] conditions.
  DeviceProfileState resolve({required DeviceSpecs specs, required DeviceTier baseTier, required DeviceLiveState live}) {
    final tier = baseTier.stepDown(_thermalSteps(live.thermal) + live.memoryDrops + live.jankDrops);
    final budget = budgetFor(tier);
    final motion = _motion(budget.motion, live);
    final lowStorage = _isLowStorage(specs);
    final diskCache = lowStorage && budget.diskCacheBytes > lowStorageDiskCacheBytes ? lowStorageDiskCacheBytes : budget.diskCacheBytes;
    return DeviceProfileState(
      specs: specs,
      baseTier: baseTier,
      tier: tier,
      motion: motion,
      blur: budget.blur,
      shaders: budget.shaders,
      particles: budget.particles && !live.powerSave,
      autoplayVideo: budget.autoplayVideo && !live.powerSave,
      // Decorative motion is the first thing to go whenever motion is cut.
      decorativeMotion: budget.decorativeMotion && motion == MotionLevel.full,
      imageCacheBytes: budget.imageCacheBytes,
      imageCacheCount: budget.imageCacheCount,
      diskCacheBytes: diskCache,
      listCacheExtent: budget.listCacheExtent,
      lowStorage: lowStorage,
      live: live,
    );
  }

  int _thermalSteps(DeviceThermal thermal) => switch (thermal) {
    DeviceThermal.critical => criticalThermalSteps,
    DeviceThermal.hot => hotThermalSteps,
    _ => 0,
  };

  MotionLevel _motion(MotionLevel base, DeviceLiveState live) {
    if (live.reduceMotion || live.animationScale <= 0) return MotionLevel.off;
    if (live.powerSave && base == MotionLevel.full) return MotionLevel.reduced;
    return base;
  }

  // Unknown disk sizes (0) must not look like a full disk.
  bool _isLowStorage(DeviceSpecs specs) {
    if (specs.totalDiskBytes <= 0) return false;
    return specs.freeDiskBytes < lowStorageFreeBytes || specs.freeDiskBytes < specs.totalDiskBytes * lowStorageFreeRatio;
  }
}
