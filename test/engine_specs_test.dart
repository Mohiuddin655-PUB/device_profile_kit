import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:device_profile_kit/src/device_profile_engine.dart';
import 'package:flutter_test/flutter_test.dart';

import 'engine_fakes.dart';

const int _gb = 1024 * 1024 * 1024;

typedef _Started = ({DeviceProfileEngine engine, FakeChannel channel, RecordingDelegate delegate, List<DeviceProfileState> states});

Future<_Started> _start(List<DeviceSpecs?> answers, {RecordingDelegate? delegate}) async {
  final channel = FakeChannel(answers);
  final recorder = delegate ?? RecordingDelegate();
  final states = <DeviceProfileState>[];
  final engine = engineOn(channel, recorder, states);
  addTearDown(engine.dispose);
  await engine.start();
  return (engine: engine, channel: channel, delegate: recorder, states: states);
}

void main() {
  test('the high specs used here do classify high', () {
    expect(const DeviceTierRules().classify(highSpecs), DeviceTier.high);
  });

  group('a failed first read', () {
    testWidgets('is tried again after 2 s, and the tier is classified from it', (tester) async {
      final kit = await _start([null, highSpecs]);
      expect(kit.states.last.baseTier, DeviceTier.mid);
      await tester.pump(const Duration(seconds: 2));
      expect(kit.states.last.baseTier, DeviceTier.high);
      expect(kit.delegate.changes, [DeviceProfileReason.initial, DeviceProfileReason.refresh]);
    });

    testWidgets('keeps the forced tier on top of the new classification', (tester) async {
      final delegate = RecordingDelegate()..forced = (specs) => specs.totalRamBytes > 0 ? DeviceTier.low : null;
      final kit = await _start([null, highSpecs], delegate: delegate);
      expect(kit.states.last.baseTier, DeviceTier.mid);
      await tester.pump(const Duration(seconds: 2));
      expect(kit.states.last.baseTier, DeviceTier.low);
    });

    testWidgets('backs off 2, 10 and 30 s, then waits for a resume or refresh', (tester) async {
      final kit = await _start([null, null, null, null, highSpecs]);
      for (final wait in const [2, 10, 30, 60]) {
        await tester.pump(Duration(seconds: wait));
        expect(kit.states.last.baseTier, DeviceTier.mid, reason: 'after $wait s');
      }
      await kit.engine.refreshSpecs();
      expect(kit.states.last.baseTier, DeviceTier.high);
    });
  });

  group('a refresh', () {
    testWidgets('of drifting values only keeps them readable but tells no one', (tester) async {
      final kit = await _start([highSpecs]);
      final before = kit.states.last;
      kit.channel.refreshAnswer = {
        DeviceProfileKeys.availableRamBytes: 2 * _gb,
        DeviceProfileKeys.freeDiskBytes: 40 * _gb,
        DeviceProfileKeys.batteryLevel: 0.53,
      };
      await kit.engine.refreshSpecs();
      expect(kit.states.last, before);
      expect(kit.states.last.hashCode, before.hashCode);
      expect(kit.states.last.specs.availableRamBytes, 2 * _gb);
      expect(kit.states.last.specs.battery.level, 0.53);
      expect(kit.delegate.changes, [DeviceProfileReason.initial]);
    });

    testWidgets('that crosses into low storage tells', (tester) async {
      final kit = await _start([highSpecs]);
      kit.channel.refreshAnswer = {DeviceProfileKeys.freeDiskBytes: _gb};
      await kit.engine.refreshSpecs();
      expect(kit.states.last.lowStorage, isTrue);
      expect(kit.delegate.changes.last, DeviceProfileReason.refresh);
    });

    testWidgets('that brings new tier inputs classifies again', (tester) async {
      final kit = await _start([highSpecs]);
      kit.channel.refreshAnswer = {DeviceProfileKeys.totalRamBytes: 2 * _gb};
      await kit.engine.refreshSpecs();
      expect(kit.states.last.baseTier, DeviceTier.low);
      expect(kit.delegate.changes.last, DeviceProfileReason.refresh);
    });

    testWidgets('picks up thermal, power save, motion and accessibility missed while suspended', (tester) async {
      final kit = await _start([highSpecs]);
      kit.channel.refreshAnswer = {DeviceProfileKeys.powerSave: false, DeviceProfileKeys.fontScale: 1.0};
      await kit.engine.refreshSpecs();
      expect(kit.delegate.changes, [DeviceProfileReason.initial], reason: 'nothing that matters changed');
      kit.channel.refreshAnswer = {
        DeviceProfileKeys.thermal: 2,
        DeviceProfileKeys.powerSave: true,
        DeviceProfileKeys.reduceMotion: true,
        DeviceProfileKeys.fontScale: 1.5,
      };
      await kit.engine.refreshSpecs();
      final live = kit.states.last.live;
      expect((live.thermal, live.powerSave, live.reduceMotion, live.accessibility.fontScale), (DeviceThermal.hot, true, true, 1.5));
      expect(kit.states.last.tier, DeviceTier.mid);
      expect(kit.states.last.motion, MotionLevel.off);
      expect(kit.delegate.changes.last, DeviceProfileReason.refresh);
    });
  });

  test('a battery level in another 5% step is a different snapshot', () {
    DeviceProfileState at(double level) => const DeviceProfilePolicy().resolve(
      specs: DeviceSpecs.fromMap({...highSpecs.toJson(), DeviceProfileKeys.batteryLevel: level}),
      baseTier: DeviceTier.high,
      live: const DeviceLiveState(),
    );
    expect(at(0.51), at(0.53));
    expect(at(0.45), isNot(at(0.5)));
  });

  test('isEmulator is read, written, merged and does not change the tier', () {
    final emulator = DeviceSpecs.fromMap({...highSpecs.toJson(), DeviceProfileKeys.isEmulator: true});
    expect(emulator.isEmulator, isTrue);
    expect(highSpecs.isEmulator, isFalse);
    expect(emulator.toJson()[DeviceProfileKeys.isEmulator], isTrue);
    expect(highSpecs.merge({DeviceProfileKeys.isEmulator: true})?.isEmulator, isTrue);
    expect(const DeviceTierRules().classify(emulator), const DeviceTierRules().classify(highSpecs));
  });
}
