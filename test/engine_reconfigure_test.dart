import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:device_profile_kit/src/device_profile_engine.dart';
import 'package:flutter_test/flutter_test.dart';

import 'engine_fakes.dart';

void reconfigure(DeviceProfileEngine engine, {required RecordingDelegate delegate, int maxMemoryDrops = 1, DeviceTierRules rules = const DeviceTierRules()}) =>
    engine.reconfigure(
      delegate: delegate,
      rules: rules,
      policy: const DeviceProfilePolicy(),
      jank: const JankConfig(enabled: false),
      specsTimeout: const Duration(seconds: 1),
      maxMemoryDrops: maxMemoryDrops,
      memoryRecovery: null,
      refreshEvery: const Duration(minutes: 1),
      featureRules: const {},
      networkQuality: const NetworkQualityConfig(),
    );

void main() {
  testWidgets('new drop settings keep the drops in force, cut to the new cap', (tester) async {
    final channel = FakeChannel([highSpecs]);
    final states = <DeviceProfileState>[];
    final engine = engineOn(channel, RecordingDelegate(), states, maxMemoryDrops: 2);
    addTearDown(engine.dispose);
    await engine.start();
    channel
      ..signal(DeviceProfileKeys.memoryPressure)
      ..signal(DeviceProfileKeys.memoryPressure);
    await tester.pump();
    expect(states.last.tier, DeviceTier.low);
    reconfigure(engine, delegate: RecordingDelegate(), maxMemoryDrops: 1);
    expect(states.last.live.memoryDrops, 1);
    expect(states.last.tier, DeviceTier.mid);
    // The new drop keeper counts from where the old one stopped.
    channel.signal(DeviceProfileKeys.memoryPressure);
    await tester.pump();
    expect(states.last.live.memoryDrops, 1);
  });

  testWidgets('a later delegate gets the hooks, and its forced tier is asked at once', (tester) async {
    final channel = FakeChannel([highSpecs]);
    final first = RecordingDelegate();
    final states = <DeviceProfileState>[];
    final engine = engineOn(channel, first, states);
    addTearDown(engine.dispose);
    await engine.start();
    final second = RecordingDelegate()..forced = (_) => DeviceTier.low;
    reconfigure(engine, delegate: second);
    expect(states.last.baseTier, DeviceTier.low);
    channel.signal(DeviceProfileKeys.memoryPressure);
    await tester.pump();
    expect((first.pressure, second.pressure), (0, 1));
  });

  testWidgets('settings given before the first read finishes are the ones it starts with', (tester) async {
    final channel = FakeChannel([highSpecs]);
    final states = <DeviceProfileState>[];
    final engine = engineOn(channel, RecordingDelegate(), states);
    addTearDown(engine.dispose);
    final started = engine.start();
    reconfigure(engine, delegate: RecordingDelegate()..forced = (_) => DeviceTier.low);
    expect(states, isEmpty);
    await started;
    expect(states.single.baseTier, DeviceTier.low);
  });
}
