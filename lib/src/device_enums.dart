import '../keys/device_profile_keys.dart';

/// How capable the device is, from weakest to strongest.
enum DeviceTier {
  /// Weak devices: keep the UI light.
  low,

  /// Typical devices.
  mid,

  /// Strong devices: everything on.
  high;

  /// This tier moved [steps] down, never below [low].
  DeviceTier stepDown([int steps = 1]) {
    if (steps <= 0) return this;
    final next = index - steps;
    return DeviceTier.values[next < 0 ? 0 : next];
  }
}

/// How much motion the UI should use.
enum MotionLevel {
  /// All animations.
  full,

  /// Short, simple animations only.
  reduced,

  /// No animations; transitions jump to the end.
  off,
}

/// Heavy UI that a profile can switch off.
enum DeviceFeature {
  /// Backdrop and image blur, off on the low tier. A cheap static blur (a pre-blurred asset, a glow drawn
  /// once) needs no gate. Size a sigma with `DeviceProfile.i.blurSigma`.
  blur,

  /// Backdrop blur (`BackdropFilter`) on its own switch, which blurs whatever is behind it again on every frame
  /// it changes. Follows [blur] by default; a feature rule or `DeviceTierLimits.backdropBlur` can turn it off
  /// alone, and a feature rule turning [blur] off turns it off too.
  backdropBlur,

  /// Fragment shaders.
  shaders,

  /// Particle effects.
  particles,

  /// Videos that start without a tap.
  autoplayVideo,

  /// Motion that only decorates (shimmers, idle loops, parallax).
  decorativeMotion,
}

/// The device's thermal level, normalised across platforms.
enum DeviceThermal {
  /// Cool.
  normal,

  /// Warm, not yet throttling much.
  warm,

  /// Hot: the system is throttling.
  hot,

  /// Critical: the system may shut work down.
  critical;

  /// The level for a native value 0..3; out-of-range values are clamped.
  static DeviceThermal fromLevel(int level) {
    if (level <= 0) return normal;
    if (level >= critical.index) return critical;
    return values[level];
  }
}

/// Why the profile was computed again.
enum DeviceProfileReason {
  /// The first profile after `init`, or the one after a later `init` applied its settings.
  initial,

  /// The delegate's forced tier changed.
  forcedTier,

  /// The thermal level changed.
  thermal,

  /// Battery saver or Low Power Mode changed.
  powerSave,

  /// Reduce motion or the animation scale changed.
  motion,

  /// The system ran short of memory, or stayed calm long enough after it.
  memoryPressure,

  /// Too many slow frames, or smooth again after them.
  jank,

  /// Battery level or charging changed.
  battery,

  /// Network type, metered, Data Saver or the link estimate changed.
  network,

  /// The requests the app reported moved the network quality to another level, or aged out.
  networkQuality,

  /// Bold text, high contrast or font scale changed.
  accessibility,

  /// A test override was set or cleared.
  override,

  /// The drifting specs (free disk, available RAM, battery, network) were read again.
  refresh,
}

/// Live listeners that run natively only while something in the app uses them.
///
/// Thermal, power save, reduce motion and memory pressure always run, because
/// the tier depends on them. A group that is not watched keeps the values read
/// at init and on each resume refresh: a snapshot, not live.
enum DeviceSignalGroup {
  /// Battery level and charging.
  battery(DeviceProfileKeys.groupBattery),

  /// Network type, metered, Data Saver and the link estimate.
  network(DeviceProfileKeys.groupNetwork),

  /// Bold text, high contrast and font scale.
  accessibility(DeviceProfileKeys.groupAccessibility);

  const DeviceSignalGroup(this.key);

  /// The name the native side knows the group by.
  final String key;
}
