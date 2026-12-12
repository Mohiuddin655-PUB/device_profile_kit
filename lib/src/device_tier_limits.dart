import 'device_enums.dart';

const int _mb = 1024 * 1024;

/// What one [DeviceTier] may use before live conditions are applied.
class DeviceTierLimits {
  /// Creates a budget.
  const DeviceTierLimits({
    required this.motion,
    required this.blur,
    this.backdropBlur,
    required this.shaders,
    required this.particles,
    required this.autoplayVideo,
    required this.decorativeMotion,
    required this.imageCacheBytes,
    required this.imageCacheCount,
    required this.diskCacheBytes,
    required this.listCacheExtent,
  });

  /// Default budget for [DeviceTier.low].
  static const DeviceTierLimits low = DeviceTierLimits(
    motion: MotionLevel.reduced,
    blur: false,
    shaders: false,
    particles: false,
    autoplayVideo: false,
    decorativeMotion: true,
    imageCacheBytes: 50 * _mb,
    imageCacheCount: 300,
    diskCacheBytes: 100 * _mb,
    listCacheExtent: 250,
  );

  /// Default budget for [DeviceTier.mid].
  static const DeviceTierLimits mid = DeviceTierLimits(
    motion: MotionLevel.full,
    blur: true,
    shaders: false,
    particles: true,
    autoplayVideo: true,
    decorativeMotion: true,
    imageCacheBytes: 100 * _mb,
    imageCacheCount: 600,
    diskCacheBytes: 250 * _mb,
    listCacheExtent: 500,
  );

  /// Default budget for [DeviceTier.high].
  static const DeviceTierLimits high = DeviceTierLimits(
    motion: MotionLevel.full,
    blur: true,
    shaders: true,
    particles: true,
    autoplayVideo: true,
    decorativeMotion: true,
    imageCacheBytes: 200 * _mb,
    imageCacheCount: 1000,
    diskCacheBytes: 500 * _mb,
    listCacheExtent: 1000,
  );

  /// Motion level.
  final MotionLevel motion;

  /// Whether blur is allowed: backdrop and image blur, as in 1.3.0.
  final bool blur;

  /// Whether backdrop blur is allowed; null (every default) follows [blur], so it only differs when set here.
  final bool? backdropBlur;

  /// Whether shaders are allowed.
  final bool shaders;

  /// Whether particle effects are allowed.
  final bool particles;

  /// Whether videos may start without a tap.
  final bool autoplayVideo;

  /// Whether decorative motion is allowed; it also needs full motion.
  final bool decorativeMotion;

  /// Image memory cache size in bytes.
  final int imageCacheBytes;

  /// Image memory cache entry count.
  final int imageCacheCount;

  /// Disk cache size in bytes.
  final int diskCacheBytes;

  /// List preload distance in logical pixels (`cacheExtent`).
  final double listCacheExtent;
}

/// The old name of [DeviceTierLimits], kept so apps written for 0.x still build.
@Deprecated('Use DeviceTierLimits; it was renamed so it is not confused with the load budget (DeviceBudget).')
typedef DeviceTierBudget = DeviceTierLimits;
