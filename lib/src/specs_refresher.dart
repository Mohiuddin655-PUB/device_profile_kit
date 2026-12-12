import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../error_codes/device_profile_errors.dart';
import 'device_profile_channel.dart';

/// Reads the specs that drift (available RAM, free disk, battery, network)
/// again on resume, at most once per [every], or whenever [now] is called.
class SpecsRefresher {
  /// Creates a refresher; call [start] to follow resumes.
  SpecsRefresher({required this.channel, required this.timeout, required this.every, required this.onSpecs, required this.onError, this.before});

  /// Native channels.
  final DeviceProfileChannel channel;

  /// Longest wait for the native answer.
  final Duration timeout;

  /// Least time between two refreshes caused by resumes.
  final Duration every;

  /// Receives the fresh values, keyed like the specs map.
  final void Function(Map<Object?, Object?> fresh) onSpecs;

  /// Receives failures with their error code.
  final void Function(String code, Object error, StackTrace stack) onError;

  /// Runs before each refresh, such as trying the full specs again while they are missing.
  final Future<void> Function()? before;

  final Stopwatch _sinceLast = Stopwatch();
  AppLifecycleListener? _lifecycle;
  Future<void>? _running;

  /// Starts following resumes; the specs were just read, so the clock starts now.
  void start() {
    _sinceLast.start();
    _lifecycle ??= AppLifecycleListener(onResume: _onResume);
  }

  /// Stops following resumes.
  void dispose() {
    _lifecycle?.dispose();
    _lifecycle = null;
  }

  /// Reads now; a call while one is running waits for that one.
  Future<void> now() => _running ??= _read().whenComplete(() => _running = null);

  void _onResume() {
    if (_sinceLast.elapsed < every) return;
    unawaited(now());
  }

  Future<void> _read() async {
    _sinceLast
      ..reset()
      ..start();
    await before?.call();
    try {
      onSpecs(await channel.refresh().timeout(timeout));
    } on MissingPluginException {
      // An older native side without refresh: nothing drifts, nothing to report.
    } on Object catch (error, stack) {
      onError(DeviceProfileErrors.refreshFailed, error, stack);
    }
  }
}
