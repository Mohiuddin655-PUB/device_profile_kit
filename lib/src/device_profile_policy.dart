import 'device_enums.dart';
import 'device_live_state.dart';
import 'device_profile_state.dart';
import 'device_specs.dart';
import 'device_tier_limits.dart';
import 'rules/device_override.dart';
import 'rules/device_rule.dart';

/// Turns a tier and the live conditions into a [DeviceProfileState].
class DeviceProfilePolicy {
  /// Creates a policy; the defaults suit most apps.
  const DeviceProfilePolicy({
    this.low = DeviceTierLimits.low,
    this.mid = DeviceTierLimits.mid,
    this.high = DeviceTierLimits.high,
    this.lowStorageFreeBytes = 1536 * 1024 * 1024,
    this.lowStorageFreeRatio = 0.05,
    this.lowStorageDiskCacheBytes = 50 * 1024 * 1024,
    this.hotThermalSteps = 1,
    this.criticalThermalSteps = 2,
  });

  /// Budget for [DeviceTier.low].
  final DeviceTierLimits low;

  /// Budget for [DeviceTier.mid].
  final DeviceTierLimits mid;

  /// Budget for [DeviceTier.high].
  final DeviceTierLimits high;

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
  DeviceTierLimits budgetFor(DeviceTier tier) => switch (tier) {
    DeviceTier.low => low,
    DeviceTier.mid => mid,
    DeviceTier.high => high,
  };

  /// The snapshot for [baseTier] under [live] conditions.
  ///
  /// [override] forces conditions for testing; [featureRules] replace the
  /// budget's flag for each feature they name.
  DeviceProfileState resolve({
    required DeviceSpecs specs,
    required DeviceTier baseTier,
    required DeviceLiveState live,
    DeviceOverride? override,
    Map<DeviceFeature, DeviceRule> featureRules = const {},
  }) {
    // The forced conditions go into live too, so rules and presets see them.
    final now = override?.applyTo(live) ?? live;
    final tier = override?.tier ?? baseTier.stepDown(_thermalSteps(now.thermal) + now.memoryDrops + now.jankDrops);
    final budget = budgetFor(tier);
    final motion = override?.motion ?? _motion(budget.motion, now);
    final lowStorage = override?.lowStorage ?? _isLowStorage(specs);
    final diskCache = lowStorage && budget.diskCacheBytes > lowStorageDiskCacheBytes ? lowStorageDiskCacheBytes : budget.diskCacheBytes;
    final state = DeviceProfileState(
      specs: specs,
      baseTier: baseTier,
      tier: tier,
      motion: motion,
      blur: budget.blur,
      backdropBlur: budget.backdropBlur ?? budget.blur,
      shaders: budget.shaders,
      particles: budget.particles && !now.powerSave,
      autoplayVideo: budget.autoplayVideo && !now.powerSave,
      // Decorative motion is the first thing to go whenever motion is cut.
      decorativeMotion: budget.decorativeMotion && motion == MotionLevel.full,
      imageCacheBytes: budget.imageCacheBytes,
      imageCacheCount: budget.imageCacheCount,
      diskCacheBytes: diskCache,
      listCacheExtent: budget.listCacheExtent,
      lowStorage: lowStorage,
      live: now,
    );
    if (featureRules.isEmpty) return state;
    final flags = {for (final entry in featureRules.entries) entry.key: entry.value.resolve(state)};
    // Before the split, a rule on blur covered backdrop blur too; it still turns it off unless backdrop has its own.
    if (flags[DeviceFeature.blur] == false && !featureRules.containsKey(DeviceFeature.backdropBlur)) flags[DeviceFeature.backdropBlur] = false;
    return state.withFeatures(flags);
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
