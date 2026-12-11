import 'dart:async';

import '../error_codes/device_profile_errors.dart';
import '../keys/device_profile_keys.dart';
import 'device_enums.dart';
import 'device_live_state.dart';
import 'device_profile_channel.dart';
import 'device_profile_delegate.dart';
import 'device_profile_policy.dart';
import 'device_profile_state.dart';
import 'device_specs.dart';
import 'device_tier_rules.dart';
import 'jank_monitor.dart';

/// Reads specs, follows live signals and jank, and reports each new snapshot.
///
/// Kept apart from `DeviceProfile` so a dispose and a later init start clean.
class DeviceProfileEngine {
  /// Creates an engine; [onState] gets every snapshot that really changed.
  DeviceProfileEngine({
    required this.delegate,
    required this.rules,
    required this.policy,
    required this.jank,
    required this.specsTimeout,
    required this.maxMemoryDrops,
    required this.onState,
    this.channel = const DeviceProfileChannel(),
  });

  /// The app's hooks.
  final DeviceProfileDelegate delegate;

  /// Tier thresholds.
  final DeviceTierRules rules;

  /// Tier and live state to snapshot.
  final DeviceProfilePolicy policy;

  /// Jank settings.
  final JankConfig jank;

  /// Longest wait for the native specs.
  final Duration specsTimeout;

  /// Most sticky drops from memory pressure.
  final int maxMemoryDrops;

  /// Receives each changed snapshot.
  final void Function(DeviceProfileState state) onState;

  /// Native channels.
  final DeviceProfileChannel channel;

  DeviceSpecs _specs = const DeviceSpecs();
  DeviceTier _baseTier = DeviceTier.mid;
  DeviceLiveState _live = const DeviceLiveState();
  DeviceProfileState? _last;
  StreamSubscription<DeviceSignal>? _signals;
  JankMonitor? _jankMonitor;
  bool _disposed = false;

  /// Reads specs and starts watching; reports the first snapshot.
  Future<void> start() async {
    _specs = await _readSpecs();
    if (_disposed) return;
    _baseTier = _forcedTier() ?? rules.classify(_specs);
    _live = DeviceLiveState.fromSpecs(_specs);
    _signals = channel.signals().listen(_onSignal, onError: (Object error, StackTrace stack) => _report(DeviceProfileErrors.signalsFailed, error, stack));
    _jankMonitor = JankMonitor(onJank: _onJank, config: jank)..start();
    _emit(DeviceProfileReason.initial, always: true);
  }

  /// Asks the delegate for its forced tier again, such as after remote config loads.
  void refreshForcedTier() {
    if (_disposed || _last == null) return;
    _baseTier = _forcedTier() ?? rules.classify(_specs);
    _emit(DeviceProfileReason.forcedTier);
  }

  /// Stops every listener; safe to call more than once.
  void dispose() {
    _disposed = true;
    unawaited(_signals?.cancel());
    _signals = null;
    _jankMonitor?.dispose();
    _jankMonitor = null;
  }

  Future<DeviceSpecs> _readSpecs() async {
    try {
      return await channel.specs().timeout(specsTimeout);
    } on TimeoutException catch (error, stack) {
      _report(DeviceProfileErrors.specsTimeout, error, stack);
    } on Object catch (error, stack) {
      _report(DeviceProfileErrors.specsFailed, error, stack);
    }
    return const DeviceSpecs();
  }

  DeviceTier? _forcedTier() {
    try {
      return delegate.forcedTier(_specs);
    } on Object catch (error, stack) {
      _report(DeviceProfileErrors.delegateFailed, error, stack);
      return null;
    }
  }

  void _onSignal(DeviceSignal signal) {
    final value = signal.value;
    switch (signal.type) {
      case DeviceProfileKeys.thermal when value is num:
        _update(_live.copyWith(thermal: DeviceThermal.fromLevel(value.toInt())), DeviceProfileReason.thermal);
      case DeviceProfileKeys.powerSave when value is bool:
        _update(_live.copyWith(powerSave: value), DeviceProfileReason.powerSave);
      case DeviceProfileKeys.reduceMotion when value is bool:
        _update(_live.copyWith(reduceMotion: value), DeviceProfileReason.motion);
      case DeviceProfileKeys.animationScale when value is num:
        _update(_live.copyWith(animationScale: value.toDouble()), DeviceProfileReason.motion);
      case DeviceProfileKeys.memoryPressure:
        // Sticky on purpose: a device that ran short once will likely again.
        if (_live.memoryDrops >= maxMemoryDrops) return;
        _update(_live.copyWith(memoryDrops: _live.memoryDrops + 1), DeviceProfileReason.memoryPressure);
    }
  }

  void _onJank() => _update(_live.copyWith(jankDrops: _live.jankDrops + 1), DeviceProfileReason.jank);

  void _update(DeviceLiveState live, DeviceProfileReason reason) {
    if (_disposed) return;
    _live = live;
    _emit(reason);
  }

  void _emit(DeviceProfileReason reason, {bool always = false}) {
    final state = policy.resolve(specs: _specs, baseTier: _baseTier, live: _live);
    if (!always && state == _last) return;
    _last = state;
    onState(state);
    try {
      delegate.onProfileChanged(state, reason);
    } on Object catch (error, stack) {
      _report(DeviceProfileErrors.delegateFailed, error, stack);
    }
  }

  void _report(String code, Object error, StackTrace stack) {
    try {
      delegate.onError(code, error, stack);
    } on Object {
      // The delegate's error hook failing must not take the kit down with it.
    }
  }
}
