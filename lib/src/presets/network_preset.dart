import '../device_profile_state.dart';
import '../network/network_quality.dart';
import '../rules/device_resolver.dart';

/// What network work may use on one tier.
class NetworkBudget {
  /// Creates a budget.
  const NetworkBudget({required this.pageSize, required this.imageScale, required this.prefetch});

  /// Items per page for paged lists.
  final int pageSize;

  /// Multiply an image's shown size by this to pick the resolution to download.
  final double imageScale;

  /// The next page or item may be fetched before the user asks.
  final bool prefetch;

  /// A copy with the given fields changed.
  NetworkBudget copyWith({int? pageSize, double? imageScale, bool? prefetch}) =>
      NetworkBudget(pageSize: pageSize ?? this.pageSize, imageScale: imageScale ?? this.imageScale, prefetch: prefetch ?? this.prefetch);

  @override
  bool operator ==(Object other) => other is NetworkBudget && other.pageSize == pageSize && other.imageScale == imageScale && other.prefetch == prefetch;

  @override
  int get hashCode => Object.hash(pageSize, imageScale, prefetch);
}

/// Network sizes per tier, cut back on metered, Data Saver, a poor network and
/// offline. Copy and change it: `NetworkPreset(prefetchOnMetered: false)`.
/// Resolving it keeps the network signals and quality live.
class NetworkPreset implements DeviceResolver<NetworkBudget> {
  /// Creates a preset; the defaults suit most apps.
  const NetworkPreset({
    this.low = lowBudget,
    this.mid = midBudget,
    this.high = highBudget,
    this.prefetchOnMetered = true,
    this.prefetchOnDataSaver = false,
    this.dataSaverImageScale = 0.5,
    this.prefetchOnPoorNetwork = false,
    this.poorNetworkImageScale = 0.5,
  });

  /// Default for the low tier.
  static const NetworkBudget lowBudget = NetworkBudget(pageSize: 15, imageScale: 0.5, prefetch: false);

  /// Default for the mid tier.
  static const NetworkBudget midBudget = NetworkBudget(pageSize: 30, imageScale: 0.75, prefetch: true);

  /// Default for the high tier.
  static const NetworkBudget highBudget = NetworkBudget(pageSize: 50, imageScale: 1, prefetch: true);

  /// Budget on [DeviceTier.low].
  final NetworkBudget low;

  /// Budget on [DeviceTier.mid].
  final NetworkBudget mid;

  /// Budget on [DeviceTier.high].
  final NetworkBudget high;

  /// Whether prefetch stays on over a metered network.
  final bool prefetchOnMetered;

  /// Whether prefetch stays on under Data Saver or Low Data Mode.
  final bool prefetchOnDataSaver;

  /// Image scale cap under Data Saver or Low Data Mode.
  final double dataSaverImageScale;

  /// Whether prefetch stays on while the network quality is poor.
  final bool prefetchOnPoorNetwork;

  /// Image scale cap while the network quality is poor.
  final double poorNetworkImageScale;

  @override
  NetworkBudget resolve(DeviceProfileState state) {
    final base = state.pick(low: low, mid: mid, high: high);
    final connection = state.live.connection;
    final poor = state.live.networkQuality == NetworkQuality.poor;
    final prefetch =
        base.prefetch &&
        !connection.offline &&
        (prefetchOnMetered || !connection.metered) &&
        (prefetchOnDataSaver || !connection.dataSaver) &&
        (prefetchOnPoorNetwork || !poor);
    var scale = base.imageScale;
    if (connection.dataSaver && scale > dataSaverImageScale) scale = dataSaverImageScale;
    if (poor && scale > poorNetworkImageScale) scale = poorNetworkImageScale;
    return base.copyWith(prefetch: prefetch, imageScale: scale);
  }
}
