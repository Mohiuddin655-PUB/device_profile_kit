import '../device_enums.dart';
import '../device_profile_state.dart';
import '../network/network_quality.dart';
import '../rules/device_resolver.dart';
import '../rules/device_rule.dart';

/// What media may use on one tier.
class MediaBudget {
  /// Creates a budget.
  const MediaBudget({required this.autoplayVideo, required this.videoMaxHeight, required this.imageScale, required this.prefetchCount});

  /// Videos may start without a tap. The answer for a player: it needs the tier's budget, the policy's
  /// `allows(DeviceFeature.autoplayVideo)` (battery saver, feature rules) and [MediaPreset.autoplayRule]
  /// (heat, Data Saver, low battery) plus a network that isn't poor.
  final bool autoplayVideo;

  /// The tallest video rendition to pick, in pixels (480, 720, 1080…).
  final int videoMaxHeight;

  /// Multiply an image's shown size by this for its decode size (`cacheWidth`),
  /// so weak devices decode smaller bitmaps. It follows the live tier, so heat or jank change it mid-session;
  /// for cache keys and decode widths use `DeviceProfile.i.sessionMedia.imageScale`, which doesn't.
  final double imageScale;

  /// How many items ahead of the visible one to preload (images, videos).
  final int prefetchCount;

  /// A copy with the given fields changed.
  MediaBudget copyWith({bool? autoplayVideo, int? videoMaxHeight, double? imageScale, int? prefetchCount}) => MediaBudget(
    autoplayVideo: autoplayVideo ?? this.autoplayVideo,
    videoMaxHeight: videoMaxHeight ?? this.videoMaxHeight,
    imageScale: imageScale ?? this.imageScale,
    prefetchCount: prefetchCount ?? this.prefetchCount,
  );

  @override
  bool operator ==(Object other) =>
      other is MediaBudget &&
      other.autoplayVideo == autoplayVideo &&
      other.videoMaxHeight == videoMaxHeight &&
      other.imageScale == imageScale &&
      other.prefetchCount == prefetchCount;

  @override
  int get hashCode => Object.hash(autoplayVideo, videoMaxHeight, imageScale, prefetchCount);
}

/// Media sizes per tier, cut back by saving conditions. Copy and change it:
/// `MediaPreset(low: MediaPreset.lowBudget.copyWith(prefetchCount: 0))`.
/// Resolving it keeps the network signals and quality live, and battery too
/// while [autoplayRule] turns off on low battery.
class MediaPreset implements DeviceResolver<MediaBudget> {
  /// Creates a preset; the defaults suit most apps.
  const MediaPreset({
    this.low = lowBudget,
    this.mid = midBudget,
    this.high = highBudget,
    this.autoplayRule = const DeviceRule(offOnPowerSave: true, offWhenHot: true, offOnDataSaver: true, offOnLowBattery: true),
    this.meteredVideoMaxHeight = 720,
    this.savingVideoMaxHeight = 480,
    this.savingPrefetchCount = 1,
    this.autoplayOnPoorNetwork = false,
  });

  /// Default for the low tier.
  static const MediaBudget lowBudget = MediaBudget(autoplayVideo: false, videoMaxHeight: 480, imageScale: 0.5, prefetchCount: 1);

  /// Default for the mid tier.
  static const MediaBudget midBudget = MediaBudget(autoplayVideo: true, videoMaxHeight: 720, imageScale: 0.75, prefetchCount: 3);

  /// Default for the high tier.
  static const MediaBudget highBudget = MediaBudget(autoplayVideo: true, videoMaxHeight: 1080, imageScale: 1, prefetchCount: 5);

  /// Budget on [DeviceTier.low].
  final MediaBudget low;

  /// Budget on [DeviceTier.mid].
  final MediaBudget mid;

  /// Budget on [DeviceTier.high].
  final MediaBudget high;

  /// Autoplay also needs this rule to allow it.
  final DeviceRule autoplayRule;

  /// Video height cap on a metered network.
  final int meteredVideoMaxHeight;

  /// Video height cap under Data Saver or battery saver.
  final int savingVideoMaxHeight;

  /// Prefetch cap under Data Saver or battery saver.
  final int savingPrefetchCount;

  /// Whether videos may still start without a tap while the network quality is poor.
  final bool autoplayOnPoorNetwork;

  /// The budget for [tier] as it stands, with no live cuts: what `DeviceProfile.i.sessionMedia` gives for the
  /// base tier.
  MediaBudget forTier(DeviceTier tier) => switch (tier) {
    DeviceTier.low => low,
    DeviceTier.mid => mid,
    DeviceTier.high => high,
  };

  @override
  MediaBudget resolve(DeviceProfileState state) {
    final base = state.pick(low: low, mid: mid, high: high);
    final live = state.live;
    final saving = live.connection.dataSaver || live.powerSave;
    var height = base.videoMaxHeight;
    if (live.connection.metered && height > meteredVideoMaxHeight) height = meteredVideoMaxHeight;
    if (saving && height > savingVideoMaxHeight) height = savingVideoMaxHeight;
    final prefetch = saving && base.prefetchCount > savingPrefetchCount ? savingPrefetchCount : base.prefetchCount;
    // Also the policy's flag (and any feature rule replacing it), so media.autoplayVideo and
    // allows(DeviceFeature.autoplayVideo) never disagree; this one is the stricter, for players to use.
    final autoplay =
        base.autoplayVideo &&
        state.allows(DeviceFeature.autoplayVideo) &&
        (autoplayOnPoorNetwork || live.networkQuality != NetworkQuality.poor) &&
        autoplayRule.resolve(state);
    return base.copyWith(autoplayVideo: autoplay, videoMaxHeight: height, prefetchCount: prefetch);
  }
}
