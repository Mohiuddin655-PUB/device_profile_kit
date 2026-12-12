import 'device_enums.dart';
import 'device_profile_state.dart';

/// What an animation is for, which decides how early it gives way on a weak or busy device.
enum MotionClass {
  /// Tells the user what happened: a page, sheet or tab change.
  essential,

  /// Answers a touch: press, ripple, toggle.
  feedback,

  /// Only for looks: a wave, glow or card decoration.
  decorative,

  /// Runs on its own in a loop: an animated background or a shimmer.
  ambient,

  /// Costly to draw: blur, shaders, particles, Lottie.
  heavy,
}

/// How an animation of a [MotionClass] runs right now, from least to most.
enum MotionMode {
  /// Does not move; shows its still frame.
  still,

  /// Moves, but less: shorter, or fewer frames and elements.
  reduced,

  /// Moves as designed.
  full,
}

/// Which [MotionMode] each [MotionClass] gets on each tier.
class MotionRules {
  /// Creates rules; the defaults suit most apps.
  const MotionRules({
    this.low = const {
      MotionClass.essential: MotionMode.reduced,
      MotionClass.feedback: MotionMode.full,
      MotionClass.decorative: MotionMode.still,
      MotionClass.ambient: MotionMode.still,
      MotionClass.heavy: MotionMode.still,
    },
    this.mid = const {
      MotionClass.essential: MotionMode.full,
      MotionClass.feedback: MotionMode.full,
      MotionClass.decorative: MotionMode.full,
      MotionClass.ambient: MotionMode.reduced,
      MotionClass.heavy: MotionMode.reduced,
    },
    this.high = const {
      MotionClass.essential: MotionMode.full,
      MotionClass.feedback: MotionMode.full,
      MotionClass.decorative: MotionMode.full,
      MotionClass.ambient: MotionMode.full,
      MotionClass.heavy: MotionMode.full,
    },
    this.reducedDurationFactor = 0.5,
    this.reducedFps = 30,
  });

  /// Modes on [DeviceTier.low]; a class left out is [MotionMode.full].
  final Map<MotionClass, MotionMode> low;

  /// Modes on [DeviceTier.mid]; a class left out is [MotionMode.full].
  final Map<MotionClass, MotionMode> mid;

  /// Modes on [DeviceTier.high]; a class left out is [MotionMode.full].
  final Map<MotionClass, MotionMode> high;

  /// How much shorter a [MotionMode.reduced] essential or feedback animation runs.
  final double reducedDurationFactor;

  /// The most frames a second a [MotionMode.reduced] ambient or heavy animation repaints.
  final int reducedFps;

  /// The mode of [kind] under [state].
  MotionMode modeFor(MotionClass kind, DeviceProfileState state) {
    // The phone's own "remove animations" or reduce motion wins over everything.
    if (state.motion == MotionLevel.off) return MotionMode.still;
    final table = switch (state.tier) {
      DeviceTier.low => low,
      DeviceTier.mid => mid,
      DeviceTier.high => high,
    };
    final mode = table[kind] ?? MotionMode.full;
    if (state.motion == MotionLevel.full) return mode;
    // Reduced motion (battery saver, or the low tier's limits): looks-only motion stops, costly motion is cut back.
    // Heat doesn't come through here: it only drops the tier, and the table above follows the tier.
    return switch (kind) {
      MotionClass.decorative || MotionClass.ambient => MotionMode.still,
      MotionClass.heavy => mode == MotionMode.full ? MotionMode.reduced : mode,
      MotionClass.essential || MotionClass.feedback => mode,
    };
  }

  /// [duration] for [kind] under [state]: zero when still, shorter when a reduced essential or feedback animation.
  Duration durationFor(MotionClass kind, Duration duration, DeviceProfileState state) => durationForMode(kind, modeFor(kind, state), duration);

  /// [duration] for [kind] running in [mode]; zero while still, which suits implicit animations and delays only.
  Duration durationForMode(MotionClass kind, MotionMode mode, Duration duration) {
    if (mode == MotionMode.still) return Duration.zero;
    if (mode == MotionMode.full || !shortensWhenReduced(kind)) return duration;
    return duration * reducedDurationFactor;
  }

  /// [duration] for a controller of [kind] in [mode]; never zero, as `repeat` can't run on a zero period.
  ///
  /// While still it keeps [duration] and the controller rests on its still frame instead. A loop ([loops]) keeps
  /// its period while reduced, since a spinner or typing dots that spin twice as fast look broken; it repaints
  /// less often instead ([capsFrames]).
  Duration controllerDurationForMode(MotionClass kind, MotionMode mode, Duration duration, {bool loops = false}) {
    if (mode == MotionMode.still || loops) return duration;
    return durationForMode(kind, mode, duration);
  }

  /// Whether [kind] runs shorter when reduced; the others repaint less often instead.
  static bool shortensWhenReduced(MotionClass kind) => kind == MotionClass.essential || kind == MotionClass.feedback;

  /// Whether [kind] in [mode] repaints at most [reducedFps] times a second; a loop ([loops]) does even when it
  /// is a class that otherwise runs shorter, because it keeps its period.
  static bool capsFrames(MotionClass kind, MotionMode mode, {bool loops = false}) => mode == MotionMode.reduced && (loops || !shortensWhenReduced(kind));
}

/// Combines modes from several sources: the device, the watchdog and the load budget.
extension MotionModeOrder on MotionMode {
  /// The lower of this and [cap].
  MotionMode atMost(MotionMode cap) => index <= cap.index ? this : cap;
}
