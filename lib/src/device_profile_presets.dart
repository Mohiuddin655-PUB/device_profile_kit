part of 'device_profile.dart';

/// The presets and motion rules given to `init`, resolved for now, network reports and the blur helper.
extension DeviceProfilePresets on DeviceProfile {
  /// Media sizes for now, from the [MediaPreset] given to `init`. They follow the live tier and conditions:
  /// right for what to play or prefetch, wrong for cache keys (see [sessionMedia]).
  MediaBudget get media => _media.resolve(value);

  /// The base tier's [MediaBudget], fixed from the first snapshot after `init` for the whole session: heat,
  /// jank, memory pressure, saving modes and test overrides never move it. Use it for anything that keys a
  /// cache, such as the decode width of a `ResizeImage` (`cacheWidth = shown width * sessionMedia.imageScale`),
  /// so a tier drop doesn't decode every image again under new keys. Use [media] for everything else.
  MediaBudget get sessionMedia => _sessionMedia ?? _media.forTier(value.baseTier);

  /// Network sizes for now, from the [NetworkPreset] given to `init`.
  NetworkBudget get network => _network.resolve(value);

  /// [sigma] sized for the tier in use: low ×0.5 (when an app allows blur there), mid ×0.75, high ×1 (a smaller blur samples fewer pixels),
  /// and 0 while [DeviceFeature.blur] is off, when the filter is best left out. Pass the sigma the design
  /// uses on a strong phone.
  double blurSigma(double sigma) => value.blur ? sigma * value.pick(low: 0.5, mid: 0.75, high: 1.0) : 0;

  /// Adds one request the app's own HTTP or database wrapper timed: [latency] until the answer, and for a
  /// download its [bytes] and the [transfer] time they took. Starts the network quality.
  void reportNetworkSample({required Duration latency, int? bytes, Duration? transfer}) {
    SignalDemand.i.autoQuality();
    _engine?.reportNetworkSample(latency: latency, bytes: bytes, transfer: transfer);
  }

  /// Adds a request that failed or timed out without an answer; it counts as endlessly slow.
  void reportNetworkFailure() {
    SignalDemand.i.autoQuality();
    _engine?.reportNetworkFailure();
  }

  /// The rules that give each [MotionClass] its [MotionMode].
  MotionRules get motionRules => _motionRules;

  /// How an animation of [kind] runs right now.
  MotionMode motionFor(MotionClass kind) => _motionRules.modeFor(kind, value);

  /// [duration] for an animation of [kind]: zero when still, shorter when a reduced essential or feedback one.
  Duration motionDurationFor(MotionClass kind, Duration duration) => _motionRules.durationFor(kind, duration, value);
}
