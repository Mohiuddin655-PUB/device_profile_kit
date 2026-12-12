part of 'device_profile_engine.dart';

/// The parts built from settings, and a later `init`'s settings applied to a running engine.
extension EngineConfig on DeviceProfileEngine {
  /// Takes every setting a later `init` gave, so none is silently kept from the first call. The parts built
  /// from a setting that changed start again with it, the tier is classified again, and one snapshot is
  /// reported under the new rules. Live drops (memory, jank) and the override stay.
  void reconfigure({
    required DeviceProfileDelegate delegate,
    required DeviceTierRules rules,
    required DeviceProfilePolicy policy,
    required JankConfig jank,
    required Duration specsTimeout,
    required int maxMemoryDrops,
    required Duration? memoryRecovery,
    required Duration refreshEvery,
    required Map<DeviceFeature, DeviceRule> featureRules,
    required NetworkQualityConfig networkQuality,
  }) {
    if (_disposed) return;
    final newJank = !identical(jank, this.jank);
    final newDrops = maxMemoryDrops != this.maxMemoryDrops || memoryRecovery != this.memoryRecovery;
    final newRefresher = specsTimeout != this.specsTimeout || refreshEvery != this.refreshEvery;
    final newMeter = !identical(networkQuality, this.networkQuality);
    this
      ..delegate = delegate
      ..rules = rules
      ..policy = policy
      ..jank = jank
      ..specsTimeout = specsTimeout
      ..maxMemoryDrops = maxMemoryDrops
      ..memoryRecovery = memoryRecovery
      ..refreshEvery = refreshEvery
      ..featureRules = featureRules
      ..networkQuality = networkQuality;
    if (newMeter) {
      _meter.dispose();
      _meter = NetworkQualityMeter(config: networkQuality, onExpire: _requality);
    }
    // Still reading the first specs: start builds every part from the settings just set.
    if (_last == null) return;
    if (newDrops) _startDrops();
    if (newJank) _startJank();
    if (newRefresher && _refresher != null) _startRefresher();
    _baseTier = _forcedTier() ?? rules.classify(_specs);
    var live = _withQuality(_live);
    if (live.memoryDrops > maxMemoryDrops) live = live.copyWith(memoryDrops: maxMemoryDrops);
    _live = live;
    _emit(DeviceProfileReason.initial);
  }

  void _startRefresher() {
    _refresher?.dispose();
    _refresher = SpecsRefresher(
      channel: channel,
      timeout: specsTimeout,
      every: refreshEvery,
      onSpecs: _onFreshSpecs,
      onError: _report,
      before: () => _retry?.now() ?? Future<void>.value(),
    )..start();
  }

  void _startDrops() {
    _drops?.dispose();
    _drops = LiveDrops(maxMemoryDrops: maxMemoryDrops, memoryRecovery: memoryRecovery, read: () => _live, write: _update);
  }

  // Through _drops, not its tear-offs, so new drop settings reach a monitor that keeps running.
  void _startJank() {
    _jankMonitor?.dispose();
    _jankMonitor = JankMonitor(onJank: () => _drops?.onJank(), onRecover: () => _drops?.onJankRecover(), config: jank)..start();
  }
}
