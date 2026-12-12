/// Keys of `DeviceProfileState.toJson` and `DeviceLiveState.toJson` that the
/// native map does not already name in `DeviceProfileKeys`.
abstract final class DeviceProfileJsonKeys {
  /// The tier in use.
  static const String tier = 'tier';

  /// The tier before live drops.
  static const String baseTier = 'baseTier';

  /// The motion level.
  static const String motion = 'motion';

  /// Blur allowed.
  static const String blur = 'blur';

  /// Backdrop blur allowed.
  static const String backdropBlur = 'backdropBlur';

  /// Shaders allowed.
  static const String shaders = 'shaders';

  /// Particles allowed.
  static const String particles = 'particles';

  /// Autoplay allowed.
  static const String autoplayVideo = 'autoplayVideo';

  /// Decorative motion allowed.
  static const String decorativeMotion = 'decorativeMotion';

  /// Image memory cache bytes.
  static const String imageCacheBytes = 'imageCacheBytes';

  /// Image memory cache entries.
  static const String imageCacheCount = 'imageCacheCount';

  /// Disk cache bytes.
  static const String diskCacheBytes = 'diskCacheBytes';

  /// List preload distance.
  static const String listCacheExtent = 'listCacheExtent';

  /// Low free disk space.
  static const String lowStorage = 'lowStorage';

  /// The nested live state.
  static const String live = 'live';

  /// The nested specs.
  static const String specs = 'specs';

  /// Tier drops from memory pressure.
  static const String memoryDrops = 'memoryDrops';

  /// Tier drops from jank.
  static const String jankDrops = 'jankDrops';

  /// How well the network carries the app's requests now.
  static const String networkQuality = 'networkQuality';
}
