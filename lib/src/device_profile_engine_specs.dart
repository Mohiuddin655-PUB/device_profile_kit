part of 'device_profile_engine.dart';

// Spec reads and memory warnings, kept beside the engine so each file stays short.
extension _EngineSpecs on DeviceProfileEngine {
  Future<DeviceSpecs?> _readSpecs() => readFullSpecs(channel, specsTimeout, _report);

  DeviceTier? _forcedTier() {
    try {
      return delegate.forcedTier(_specs);
    } on Object catch (error, stack) {
      _report(DeviceProfileErrors.delegateFailed, error, stack);
      return null;
    }
  }

  void _onSignalsError(Object error, StackTrace stack) {
    if (error is MissingPluginException) return;
    _report(DeviceProfileErrors.signalsFailed, error, stack);
  }

  void _onSignal(DeviceSignal signal) {
    if (signal.type == DeviceProfileKeys.memoryPressure) return _onMemoryPressure();
    final next = applySignal(_live, signal);
    if (next != null) _update(next.live, next.reason);
  }

  // Every warning reaches the app, even at the drop cap, so it can still clear its caches.
  void _onMemoryPressure() {
    _drops?.onMemoryPressure();
    try {
      onMemoryPressure?.call();
      delegate.onMemoryPressure();
    } on Object catch (error, stack) {
      _report(DeviceProfileErrors.delegateFailed, error, stack);
    }
  }

  void _onFreshSpecs(Map<Object?, Object?> fresh) {
    final merged = _specs.merge(fresh);
    if (_disposed || merged == null) return;
    _setSpecs(merged, applyFresh(_live, fresh, merged));
  }

  // A full read after a failed start: its live values are newer than the defaults, the drops stay.
  void _onFullSpecs(DeviceSpecs specs) {
    if (_disposed) return;
    _setSpecs(specs, DeviceLiveState.fromSpecs(specs).copyWith(memoryDrops: _live.memoryDrops, jankDrops: _live.jankDrops));
  }

  void _setSpecs(DeviceSpecs specs, DeviceLiveState live) {
    final old = _specs;
    _specs = specs;
    // The delegate's forced tier stays on top of a new classification.
    if (!sameTierInputs(old, specs)) _baseTier = _forcedTier() ?? rules.classify(specs);
    _update(live, DeviceProfileReason.refresh);
  }
}
