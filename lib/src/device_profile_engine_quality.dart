part of 'device_profile_engine.dart';

/// The network quality, kept beside the engine so each file stays short.
extension EngineNetworkQuality on DeviceProfileEngine {
  /// Adds one request the app timed; listeners hear only when the level moves.
  void reportNetworkSample({required Duration latency, int? bytes, Duration? transfer}) {
    if (_disposed) return;
    _meter.add(peekConnection(_live), latency: latency, bytes: bytes, transfer: transfer);
    _requality();
  }

  /// Adds a request that failed or timed out.
  void reportNetworkFailure() {
    if (_disposed) return;
    _meter.addFailure(peekConnection(_live));
    _requality();
  }

  /// Works the level out again, such as when something first reads it.
  void requality() => _requality();

  // A sample alone must not make a snapshot: only a level that moved does.
  void _requality() {
    if (_disposed || _last == null) return;
    final next = _withQuality(_live);
    if (next == _live) return;
    _live = next;
    _emit(DeviceProfileReason.networkQuality);
  }

  // Unknown, and nothing kept, until something uses it.
  DeviceLiveState _withQuality(DeviceLiveState live) {
    if (!SignalDemand.i.qualityWanted) return live;
    return live.copyWith(networkQuality: _meter.levelFor(peekConnection(live)));
  }
}
