import 'device_enums.dart';
import 'device_live_state.dart';
import 'device_profile_json.dart';
import 'device_specs.dart';
import 'spec_drift.dart';
import 'rules/device_resolver.dart';
import 'rules/device_rule.dart';

/// One immutable snapshot of what the device should use right now.
class DeviceProfileState {
  /// Creates a snapshot.
  const DeviceProfileState({
    this.specs = const DeviceSpecs(),
    this.baseTier = DeviceTier.mid,
    this.tier = DeviceTier.mid,
    this.motion = MotionLevel.full,
    this.blur = true,
    this.backdropBlur = true,
    this.shaders = false,
    this.particles = true,
    this.autoplayVideo = true,
    this.decorativeMotion = true,
    this.imageCacheBytes = 100 * 1024 * 1024,
    this.imageCacheCount = 600,
    this.diskCacheBytes = 250 * 1024 * 1024,
    this.listCacheExtent = 500,
    this.lowStorage = false,
    this.live = const DeviceLiveState(),
  });

  /// The specs this snapshot was made from; the values that drift (available RAM, free disk, battery level)
  /// are the latest read, but changing them alone doesn't make a new snapshot for listeners.
  final DeviceSpecs specs;

  /// The tier from the specs (or the delegate's forced tier), before live drops.
  final DeviceTier baseTier;

  /// The tier in use after thermal, memory and jank drops.
  final DeviceTier tier;

  /// How much motion to use.
  final MotionLevel motion;

  /// Whether blur is allowed.
  final bool blur;

  /// Whether backdrop blur (`BackdropFilter`) is allowed; follows [blur] unless turned off on its own.
  final bool backdropBlur;

  /// Whether shaders are allowed.
  final bool shaders;

  /// Whether particle effects are allowed.
  final bool particles;

  /// Whether videos may start without a tap.
  final bool autoplayVideo;

  /// Whether purely decorative motion is allowed.
  final bool decorativeMotion;

  /// Image memory cache size in bytes.
  final int imageCacheBytes;

  /// Image memory cache entry count.
  final int imageCacheCount;

  /// Disk cache size in bytes.
  final int diskCacheBytes;

  /// List preload distance in logical pixels (`cacheExtent`).
  final double listCacheExtent;

  /// Free disk space is low, so the disk cache was shrunk.
  final bool lowStorage;

  /// The live conditions this snapshot was made under.
  final DeviceLiveState live;

  /// Whether [feature] may be shown.
  bool allows(DeviceFeature feature) => switch (feature) {
    DeviceFeature.blur => blur,
    DeviceFeature.backdropBlur => backdropBlur,
    DeviceFeature.shaders => shaders,
    DeviceFeature.particles => particles,
    DeviceFeature.autoplayVideo => autoplayVideo,
    DeviceFeature.decorativeMotion => decorativeMotion,
  };

  /// [duration] as this snapshot allows it: zero when motion is off.
  Duration motionDuration(Duration duration) => motion == MotionLevel.off ? Duration.zero : duration;

  /// The value for the current tier; [mid] falls back to [low] when left out.
  T pick<T>({required T low, T? mid, required T high}) => switch (tier) {
    DeviceTier.low => low,
    DeviceTier.mid => mid ?? low,
    DeviceTier.high => high,
  };

  /// What [resolver] gives under this snapshot, such as a [DeviceRule]'s answer.
  T valueOf<T>(DeviceResolver<T> resolver) => resolver.resolve(this);

  /// Whether [rule] allows it under this snapshot.
  bool check(DeviceResolver<bool> rule) => rule.resolve(this);

  /// A copy with each feature in [flags] set as given.
  DeviceProfileState withFeatures(Map<DeviceFeature, bool> flags) => DeviceProfileState(
    specs: specs,
    baseTier: baseTier,
    tier: tier,
    motion: motion,
    blur: flags[DeviceFeature.blur] ?? blur,
    backdropBlur: flags[DeviceFeature.backdropBlur] ?? backdropBlur,
    shaders: flags[DeviceFeature.shaders] ?? shaders,
    particles: flags[DeviceFeature.particles] ?? particles,
    autoplayVideo: flags[DeviceFeature.autoplayVideo] ?? autoplayVideo,
    decorativeMotion: flags[DeviceFeature.decorativeMotion] ?? decorativeMotion,
    imageCacheBytes: imageCacheBytes,
    imageCacheCount: imageCacheCount,
    diskCacheBytes: diskCacheBytes,
    listCacheExtent: listCacheExtent,
    lowStorage: lowStorage,
    live: live,
  );

  /// JSON with stable keys, for logs and debug screens.
  Map<String, Object?> toJson() => profileStateToJson(this);

  // Specs that differ only in drifting values make an equal snapshot, so a resume refresh wakes no one
  // unless something the profile depends on changed.
  @override
  bool operator ==(Object other) =>
      other is DeviceProfileState &&
      other.baseTier == baseTier &&
      other.tier == tier &&
      other.motion == motion &&
      other.blur == blur &&
      other.backdropBlur == backdropBlur &&
      other.shaders == shaders &&
      other.particles == particles &&
      other.autoplayVideo == autoplayVideo &&
      other.decorativeMotion == decorativeMotion &&
      other.imageCacheBytes == imageCacheBytes &&
      other.imageCacheCount == imageCacheCount &&
      other.diskCacheBytes == diskCacheBytes &&
      other.listCacheExtent == listCacheExtent &&
      other.lowStorage == lowStorage &&
      other.live == live &&
      sameSettledSpecs(other.specs, specs);

  @override
  int get hashCode => Object.hash(
    settledSpecsHash(specs),
    baseTier,
    tier,
    motion,
    blur,
    backdropBlur,
    shaders,
    particles,
    autoplayVideo,
    decorativeMotion,
    imageCacheBytes,
    imageCacheCount,
    diskCacheBytes,
    listCacheExtent,
    lowStorage,
    live,
  );

  @override
  String toString() => 'DeviceProfileState(tier ${tier.name} from ${baseTier.name}, motion ${motion.name})';
}
