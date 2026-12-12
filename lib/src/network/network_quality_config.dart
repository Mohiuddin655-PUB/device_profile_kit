import '../signals/cellular_generation.dart';
import 'network_quality.dart';

/// Where the [NetworkQuality] levels start, and how the requests the app reports are weighed.
///
/// A level holds while the median latency is at most its latency bound and the median speed at least its
/// speed bound; the worse of the two wins. Below [fairKbps] or above [fairLatency] is poor.
class NetworkQualityConfig {
  /// Creates a config; the defaults suit an app that talks to its own API.
  const NetworkQualityConfig({
    this.excellentLatency = const Duration(milliseconds: 150),
    this.goodLatency = const Duration(milliseconds: 400),
    this.fairLatency = const Duration(milliseconds: 1200),
    this.excellentKbps = 5000,
    this.goodKbps = 1000,
    this.fairKbps = 150,
    this.minSamples = 3,
    this.minSpeedSamples = 2,
    this.minSpeedBytes = 16 * 1024,
    this.window = 20,
    this.maxAge = const Duration(minutes: 2),
    this.margin = 0.2,
    this.generations = const {
      CellularGeneration.gen2: NetworkQuality.poor,
      CellularGeneration.gen3: NetworkQuality.fair,
      CellularGeneration.gen4: NetworkQuality.good,
      CellularGeneration.gen5: NetworkQuality.excellent,
    },
  });

  /// Median latency up to this is excellent.
  final Duration excellentLatency;

  /// Median latency up to this is good.
  final Duration goodLatency;

  /// Median latency up to this is fair; above it, poor.
  final Duration fairLatency;

  /// Median speed from this many kbps up is excellent.
  final int excellentKbps;

  /// Median speed from this many kbps up is good.
  final int goodKbps;

  /// Median speed from this many kbps up is fair; below it, poor.
  final int fairKbps;

  /// Recent requests needed before they win over the system's estimate.
  final int minSamples;

  /// Recent large requests needed before their speed counts.
  final int minSpeedSamples;

  /// A response smaller than this says little about speed (latency dominates), so its speed is not counted.
  final int minSpeedBytes;

  /// The most recent requests kept.
  final int window;

  /// Requests older than this are dropped.
  final Duration maxAge;

  /// How far, as a share, a median must cross a bound before the level moves, so one hovering near a bound
  /// doesn't flap.
  final double margin;

  /// The level each cellular generation gives while on cellular with nothing better to judge by.
  final Map<CellularGeneration, NetworkQuality> generations;
}
