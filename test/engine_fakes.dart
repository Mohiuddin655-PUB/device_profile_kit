import 'dart:async';

import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:device_profile_kit/src/device_profile_channel.dart';
import 'package:device_profile_kit/src/device_profile_engine.dart';
import 'package:flutter/services.dart';

/// Android specs that classify as high.
const DeviceSpecs highSpecs = DeviceSpecs(
  platform: DeviceProfileKeys.platformAndroid,
  sdkInt: 34,
  totalRamBytes: 12 * 1024 * 1024 * 1024,
  cpuCores: 8,
  cpuMaxFreqMhz: 3200,
  mediaPerformanceClass: 34,
  totalDiskBytes: 128 * 1024 * 1024 * 1024,
  freeDiskBytes: 50 * 1024 * 1024 * 1024,
  availableRamBytes: 4 * 1024 * 1024 * 1024,
  battery: DeviceBattery(level: 0.5),
);

/// Native channels answered from the test: each specs read takes the next answer, null failing it.
class FakeChannel extends DeviceProfileChannel {
  FakeChannel(this.specsAnswers);

  final List<DeviceSpecs?> specsAnswers;
  Map<Object?, Object?> refreshAnswer = const {};
  final StreamController<DeviceSignal> signalsSink = StreamController<DeviceSignal>.broadcast();

  @override
  Future<DeviceSpecs> specs() async {
    final answer = specsAnswers.isEmpty ? null : specsAnswers.removeAt(0);
    if (answer == null) throw PlatformException(code: 'busy');
    return answer;
  }

  @override
  Future<Map<Object?, Object?>> refresh() async => refreshAnswer;

  @override
  Future<void> watchGroups(Set<DeviceSignalGroup> groups) async {}

  @override
  Stream<DeviceSignal> signals() => signalsSink.stream;

  /// Sends a native signal of [type].
  void signal(String type, [Object? value]) =>
      signalsSink.add(DeviceSignal.fromEvent({DeviceProfileKeys.signalType: type, DeviceProfileKeys.signalValue: value})!);
}

/// A delegate that records what it is told.
class RecordingDelegate extends DeviceProfileDelegate {
  DeviceTier? Function(DeviceSpecs specs) forced = (_) => null;
  final List<DeviceProfileReason> changes = [];
  int pressure = 0;

  @override
  DeviceTier? forcedTier(DeviceSpecs specs) => forced(specs);

  @override
  void onProfileChanged(DeviceProfileState state, DeviceProfileReason reason) => changes.add(reason);

  @override
  void onMemoryPressure() => pressure++;
}

/// An engine on [channel] that records every snapshot into [states].
DeviceProfileEngine engineOn(
  FakeChannel channel,
  RecordingDelegate delegate,
  List<DeviceProfileState> states, {
  int maxMemoryDrops = 1,
  void Function()? onMemoryPressure,
}) => DeviceProfileEngine(
  delegate: delegate,
  rules: const DeviceTierRules(),
  policy: const DeviceProfilePolicy(),
  jank: const JankConfig(enabled: false),
  specsTimeout: const Duration(seconds: 1),
  maxMemoryDrops: maxMemoryDrops,
  memoryRecovery: null,
  onState: states.add,
  channel: channel,
  onMemoryPressure: onMemoryPressure,
);
