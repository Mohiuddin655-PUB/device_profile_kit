import 'dart:async';

import 'package:flutter/services.dart';

import '../error_codes/device_profile_errors.dart';
import 'device_profile_channel.dart';
import 'device_specs.dart';

/// Reads the full specs once: null when the read failed or timed out and is worth trying again; defaults,
/// quietly, when there is no native side at all (a test, or an embedder the kit doesn't cover).
Future<DeviceSpecs?> readFullSpecs(DeviceProfileChannel channel, Duration timeout, void Function(String code, Object error, StackTrace stack) onError) async {
  try {
    return await channel.specs().timeout(timeout);
  } on MissingPluginException {
    return const DeviceSpecs();
  } on TimeoutException catch (error, stack) {
    onError(DeviceProfileErrors.specsTimeout, error, stack);
  } on Object catch (error, stack) {
    onError(DeviceProfileErrors.specsFailed, error, stack);
  }
  return null;
}

/// Tries the full specs read again after the first one failed, so a slow start doesn't leave the tier on its
/// mid default for the whole session: after each of [delays], then only when [now] is called (on resume).
class SpecsRetry {
  /// Creates a retry; call [start] to begin the timed tries.
  SpecsRetry({required this.read, required this.onSpecs, this.delays = defaultDelays});

  /// Waits before each timed try: soon, as a slow start often clears within seconds, then less often.
  static const List<Duration> defaultDelays = [Duration(seconds: 2), Duration(seconds: 10), Duration(seconds: 30)];

  /// One full read; null when it failed.
  final Future<DeviceSpecs?> Function() read;

  /// Gets the specs once a try succeeds.
  final void Function(DeviceSpecs specs) onSpecs;

  /// Waits before each timed try.
  final List<Duration> delays;

  Timer? _timer;
  int _tries = 0;
  bool _done = false;
  Future<void>? _running;

  /// Whether the specs are still missing.
  bool get pending => !_done;

  /// Starts the timed tries.
  void start() => _schedule();

  /// Tries now unless the specs are in; a call while one runs waits for that one.
  Future<void> now() => _done ? Future<void>.value() : _run(timed: false);

  /// Stops trying.
  void dispose() {
    _done = true;
    _timer?.cancel();
    _timer = null;
  }

  void _schedule() {
    if (_done || _tries >= delays.length) return;
    _timer = Timer(delays[_tries++], () => unawaited(_timedTry()));
  }

  // A resume try may be running when the timer fires; the timed one still runs after it, if still needed.
  Future<void> _timedTry() async {
    final busy = _running;
    if (busy != null) await busy;
    if (!_done) await _run(timed: true);
  }

  Future<void> _run({required bool timed}) => _running ??= _try(timed: timed).whenComplete(() => _running = null);

  Future<void> _try({required bool timed}) async {
    final specs = await read();
    if (_done) return;
    if (specs == null) {
      // Only a timed try moves the backoff along; a resume that fails leaves the next timed try in place.
      if (timed) _schedule();
      return;
    }
    dispose();
    onSpecs(specs);
  }
}
