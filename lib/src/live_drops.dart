import 'dart:async';

import 'device_enums.dart';
import 'device_live_state.dart';

/// Tier drops from memory pressure and jank, and their steps back up.
class LiveDrops {
  /// Creates the drop keeper; [read] and [write] reach the engine's live state.
  LiveDrops({required this.maxMemoryDrops, required this.memoryRecovery, required this.read, required this.write});

  /// Most drops from memory pressure at once.
  final int maxMemoryDrops;

  /// Time without memory pressure that steps one memory drop back up; null never does.
  final Duration? memoryRecovery;

  /// The engine's current live state.
  final DeviceLiveState Function() read;

  /// Hands the engine a changed live state.
  final void Function(DeviceLiveState live, DeviceProfileReason reason) write;

  Timer? _memoryTimer;

  /// The system is short of memory.
  void onMemoryPressure() {
    // Each warning restarts the quiet period, so a drop only steps back up once memory has stayed calm.
    _restartMemoryTimer();
    final live = read();
    if (live.memoryDrops >= maxMemoryDrops) return;
    write(live.copyWith(memoryDrops: live.memoryDrops + 1), DeviceProfileReason.memoryPressure);
  }

  /// Frames stayed too slow.
  void onJank() {
    final live = read();
    write(live.copyWith(jankDrops: live.jankDrops + 1), DeviceProfileReason.jank);
  }

  /// Frames stayed smooth after a drop.
  void onJankRecover() {
    final live = read();
    if (live.jankDrops > 0) write(live.copyWith(jankDrops: live.jankDrops - 1), DeviceProfileReason.jank);
  }

  /// Stops the quiet timer.
  void dispose() {
    _memoryTimer?.cancel();
    _memoryTimer = null;
  }

  void _restartMemoryTimer() {
    _memoryTimer?.cancel();
    final quiet = memoryRecovery;
    if (quiet != null) _memoryTimer = Timer(quiet, _onMemoryQuiet);
  }

  void _onMemoryQuiet() {
    final live = read();
    if (live.memoryDrops <= 0) return;
    write(live.copyWith(memoryDrops: live.memoryDrops - 1), DeviceProfileReason.memoryPressure);
    if (live.memoryDrops > 1) _restartMemoryTimer();
  }
}
