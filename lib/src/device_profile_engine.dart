import 'dart:async';

import 'package:flutter/services.dart';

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
import 'live_drops.dart';
import 'live_signals.dart';
import 'rules/device_override.dart';
import 'rules/device_rule.dart';
import 'specs_refresher.dart';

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
    this.memoryRecovery,
    this.refreshEvery = const Duration(minutes: 1),
    this.featureRules = const {},
    this._override,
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

  /// Most drops from memory pressure at once.
  final int maxMemoryDrops;

  /// Time without memory pressure that steps one memory drop back up; null never does.
  final Duration? memoryRecovery;

  /// Least time between two spec refreshes caused by resumes.
  final Duration refreshEvery;

  /// Receives each changed snapshot.
  final void Function(DeviceProfileState state) onState;

  /// Rules that replace the budget's flag per feature.
  final Map<DeviceFeature, DeviceRule> featureRules;

  /// Native channels.
  final DeviceProfileChannel channel;

  DeviceOverride? _override;
  DeviceSpecs _specs = const DeviceSpecs();
  DeviceTier _baseTier = DeviceTier.mid;
  DeviceLiveState _live = const DeviceLiveState();
  DeviceProfileState? _last;
  StreamSubscription<DeviceSignal>? _signals;
  JankMonitor? _jankMonitor;
  SpecsRefresher? _refresher;
  LiveDrops? _drops;
  bool _disposed = false;

  /// Reads specs and starts watching; reports the first snapshot.
  Future<void> start() async {
    final native = DeviceProfileChannel.isSupported;
    if (native) _specs = await _readSpecs();
    if (_disposed) return;
    _baseTier = _forcedTier() ?? rules.classify(_specs);
    _live = DeviceLiveState.fromSpecs(_specs);
    if (native) {
      _signals = channel.signals().listen(_onSignal, onError: _onSignalsError);
      _refresher = SpecsRefresher(channel: channel, timeout: specsTimeout, every: refreshEvery, onSpecs: _onFreshSpecs, onError: _report)..start();
    }
    final drops = _drops = LiveDrops(maxMemoryDrops: maxMemoryDrops, memoryRecovery: memoryRecovery, read: () => _live, write: _update);
    _jankMonitor = JankMonitor(onJank: drops.onJank, onRecover: drops.onJankRecover, config: jank)..start();
    _emit(DeviceProfileReason.initial, always: true);
  }

  /// Asks the delegate for its forced tier again, such as after remote config loads.
  void refreshForcedTier() {
    if (_disposed || _last == null) return;
    _baseTier = _forcedTier() ?? rules.classify(_specs);
    _emit(DeviceProfileReason.forcedTier);
  }

  /// Reads the drifting specs again now.
  Future<void> refreshSpecs() => _refresher?.now() ?? Future<void>.value();

  /// Forces conditions for testing; null clears them.
  void setOverride(DeviceOverride? override) {
    _override = override;
    if (_disposed || _last == null) return;
    _emit(DeviceProfileReason.override);
  }

  /// Stops every listener; safe to call more than once.
  void dispose() {
    _disposed = true;
    unawaited(_signals?.cancel());
    _signals = null;
    _jankMonitor?.dispose();
    _jankMonitor = null;
    _refresher?.dispose();
    _refresher = null;
    _drops?.dispose();
    _drops = null;
  }

  Future<DeviceSpecs> _readSpecs() async {
    try {
      return await channel.specs().timeout(specsTimeout);
    } on MissingPluginException {
      // No native side here (a test, or an embedder the kit doesn't cover): mid defaults, quietly.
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

  void _onSignalsError(Object error, StackTrace stack) {
    if (error is MissingPluginException) return;
    _report(DeviceProfileErrors.signalsFailed, error, stack);
  }

  void _onSignal(DeviceSignal signal) {
    if (signal.type == DeviceProfileKeys.memoryPressure) return _drops?.onMemoryPressure();
    final next = applySignal(_live, signal);
    if (next != null) _update(next.live, next.reason);
  }

  // A refresh that changed nothing must not wake every listener.
  void _onFreshSpecs(Map<Object?, Object?> fresh) {
    final merged = _specs.merge(fresh);
    if (_disposed || merged == null) return;
    _specs = merged;
    _update(_live.copyWith(battery: _specs.battery, connection: _specs.connection), DeviceProfileReason.refresh);
  }

  void _update(DeviceLiveState live, DeviceProfileReason reason) {
    if (_disposed) return;
    _live = live;
    _emit(reason);
  }

  void _emit(DeviceProfileReason reason, {bool always = false}) {
    final state = policy.resolve(specs: _specs, baseTier: _baseTier, live: _live, override: _override, featureRules: featureRules);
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
