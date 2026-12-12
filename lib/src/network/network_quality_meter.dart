import 'dart:async';
import 'dart:collection';

import '../signals/device_connection.dart';
import 'network_quality.dart';
import 'network_quality_config.dart';

class _Sample {
  const _Sample(this.at, this.latencyMs, this.kbps);

  final Duration at;
  final double latencyMs;
  final double? kbps;
}

/// Turns the requests the app timed, or else the system's estimate, into a [NetworkQuality] that doesn't flap.
class NetworkQualityMeter {
  /// Creates a meter; [clock] is monotonic time, and [onExpire] runs when the oldest sample ages out, so the
  /// level can fall back to the estimate without waiting for the next request.
  NetworkQualityMeter({this.config = const NetworkQualityConfig(), Duration Function()? clock, this.onExpire}) : _clock = clock ?? _stopwatch();

  /// Thresholds and window.
  final NetworkQualityConfig config;

  /// Called when samples age out.
  final void Function()? onExpire;

  final Duration Function() _clock;
  final ListQueue<_Sample> _samples = ListQueue<_Sample>();
  NetworkQuality _level = NetworkQuality.unknown;
  DeviceConnectionType? _type;
  Timer? _expiry;
  Duration? _expiryFor;

  static Duration Function() _stopwatch() {
    final watch = Stopwatch()..start();
    return () => watch.elapsed;
  }

  /// The level last worked out.
  NetworkQuality get level => _level;

  /// Adds one request the app timed on [connection]; ignored while offline, as it says nothing of a network.
  void add(DeviceConnection connection, {required Duration latency, int? bytes, Duration? transfer}) {
    if (connection.offline) return;
    _follow(connection.type);
    final took = transfer ?? latency;
    final kbps = bytes != null && bytes >= config.minSpeedBytes && took > Duration.zero ? bytes * 8000 / took.inMicroseconds : null;
    _push(_Sample(_clock(), latency.inMicroseconds / 1000, kbps));
  }

  /// Adds a request that failed or timed out; it counts as endlessly slow.
  void addFailure(DeviceConnection connection) {
    if (connection.offline) return;
    _follow(connection.type);
    _push(_Sample(_clock(), double.infinity, null));
  }

  /// The level on [connection] now: measured when there are enough recent requests, else estimated.
  NetworkQuality levelFor(DeviceConnection connection) {
    _follow(connection.type);
    if (connection.offline) {
      _samples.clear();
      _watchExpiry();
      return _level = NetworkQuality.offline;
    }
    final now = _clock();
    while (_samples.isNotEmpty && now - _samples.first.at > config.maxAge) {
      _samples.removeFirst();
    }
    _watchExpiry();
    return _level = _measured() ?? _estimated(connection) ?? NetworkQuality.unknown;
  }

  /// Stops the expiry timer.
  void dispose() {
    _expiry?.cancel();
    _expiry = null;
  }

  // Requests timed on another network describe that one, not this; the new one starts fresh.
  void _follow(DeviceConnectionType type) {
    if (type == DeviceConnectionType.unknown) return;
    final last = _type;
    _type = type;
    if (last == null || last == type) return;
    _samples.clear();
    _level = NetworkQuality.unknown;
  }

  void _push(_Sample sample) {
    _samples.addLast(sample);
    while (_samples.length > config.window) {
      _samples.removeFirst();
    }
  }

  // One timer for the oldest sample, made again only when the oldest changes, as this runs on every update.
  void _watchExpiry() {
    final oldest = _samples.isEmpty ? null : _samples.first.at;
    if (oldest == _expiryFor) return;
    _expiry?.cancel();
    _expiry = null;
    _expiryFor = oldest;
    final expire = onExpire;
    if (oldest == null || expire == null) return;
    final left = oldest + config.maxAge - _clock();
    _expiry = Timer(left.isNegative ? Duration.zero : left + const Duration(milliseconds: 1), expire);
  }

  NetworkQuality? _measured() {
    if (_samples.length < config.minSamples) return null;
    final latency = _median([for (final sample in _samples) sample.latencyMs]);
    final grow = 1 + config.margin;
    var level = _sticky(_byLatency, latency, worse: latency * grow, better: latency / grow);
    final speeds = [for (final sample in _samples) ?sample.kbps];
    if (speeds.length < config.minSpeedSamples) return level;
    final kbps = _median(speeds);
    final bySpeed = _sticky(_bySpeed, kbps, worse: kbps / grow, better: kbps * grow);
    if (bySpeed.index < level.index) level = bySpeed;
    return level;
  }

  NetworkQuality? _estimated(DeviceConnection connection) {
    if (connection.downKbps > 0) {
      final kbps = connection.downKbps.toDouble();
      final grow = 1 + config.margin;
      return _sticky(_bySpeed, kbps, worse: kbps / grow, better: kbps * grow);
    }
    if (connection.type == DeviceConnectionType.cellular) return config.generations[connection.generation];
    return null;
  }

  // Moves off the current level only once [value] would still land past the bound with the margin counted
  // against it.
  NetworkQuality _sticky(NetworkQuality Function(double) levelOf, double value, {required double worse, required double better}) {
    final raw = levelOf(value);
    final current = _level;
    if (!current.known || raw == current) return raw;
    if (raw.index > current.index) {
      final strict = levelOf(worse);
      return strict.index > current.index ? strict : current;
    }
    final lenient = levelOf(better);
    return lenient.index < current.index ? lenient : current;
  }

  NetworkQuality _byLatency(double ms) {
    if (ms <= config.excellentLatency.inMicroseconds / 1000) return NetworkQuality.excellent;
    if (ms <= config.goodLatency.inMicroseconds / 1000) return NetworkQuality.good;
    if (ms <= config.fairLatency.inMicroseconds / 1000) return NetworkQuality.fair;
    return NetworkQuality.poor;
  }

  NetworkQuality _bySpeed(double kbps) {
    if (kbps >= config.excellentKbps) return NetworkQuality.excellent;
    if (kbps >= config.goodKbps) return NetworkQuality.good;
    if (kbps >= config.fairKbps) return NetworkQuality.fair;
    return NetworkQuality.poor;
  }

  static double _median(List<double> values) {
    final sorted = [...values]..sort();
    final mid = sorted.length ~/ 2;
    return sorted.length.isOdd ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2;
  }
}
