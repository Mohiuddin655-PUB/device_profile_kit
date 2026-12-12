import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:device_profile_kit/src/live_signals.dart';
import 'package:device_profile_kit/src/device_profile_channel.dart';
import 'package:device_profile_kit/src/spec_drift.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/kit_harness.dart';

DeviceProfileState _on(NetworkQuality quality, {DeviceTier tier = DeviceTier.high}) => stateOf(tier, live: DeviceLiveState(networkQuality: quality));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('NetworkPreset', () {
    test('on a poor network stops prefetch and caps the image scale', () {
      final budget = const NetworkPreset().resolve(_on(NetworkQuality.poor));
      expect(budget.prefetch, isFalse);
      expect(budget.imageScale, 0.5);
      expect(const NetworkPreset().resolve(_on(NetworkQuality.fair)), NetworkPreset.highBudget);
    });

    test('lets the app keep prefetch or pick its own cap', () {
      final budget = const NetworkPreset(prefetchOnPoorNetwork: true, poorNetworkImageScale: 0.75).resolve(_on(NetworkQuality.poor));
      expect(budget.prefetch, isTrue);
      expect(budget.imageScale, 0.75);
    });
  });

  test('MediaPreset turns autoplay off on a poor network unless told not to', () {
    expect(const MediaPreset().resolve(_on(NetworkQuality.poor)).autoplayVideo, isFalse);
    expect(const MediaPreset().resolve(_on(NetworkQuality.good)).autoplayVideo, isTrue);
    expect(const MediaPreset(autoplayOnPoorNetwork: true).resolve(_on(NetworkQuality.poor)).autoplayVideo, isTrue);
  });

  test('the budget takes points off on a poor network only when its cut is set', () {
    expect(const DeviceBudgetPreset().capacityFor(_on(NetworkQuality.poor)), 100);
    expect(const DeviceBudgetPreset(poorNetworkCut: 20).capacityFor(_on(NetworkQuality.poor)), 80);
    expect(const DeviceBudgetPreset(poorNetworkCut: 20).capacityFor(_on(NetworkQuality.fair)), 100);
  });

  test('DeviceRule.offOnPoorNetwork', () {
    const rule = DeviceRule(offOnPoorNetwork: true);
    expect(rule.resolve(_on(NetworkQuality.poor)), isFalse);
    expect(rule.resolve(_on(NetworkQuality.fair)), isTrue);
    expect(rule.resolve(_on(NetworkQuality.unknown)), isTrue);
  });

  test('toJson carries the quality and the link estimate', () {
    final json = _on(NetworkQuality.fair).live.toJson();
    expect(json[DeviceProfileJsonKeys.networkQuality], 'fair');
    expect(json[DeviceProfileKeys.linkDownKbps], 0);
    const specs = DeviceSpecs(connection: DeviceConnection(downKbps: 900, generation: CellularGeneration.gen4));
    expect(DeviceSpecs.fromMap(specs.toJson()).connection.generation, CellularGeneration.gen4);
    expect(DeviceSpecs.fromMap(specs.toJson()).connection.downKbps, 900);
  });

  test('the link estimate drifts: it alone makes no new snapshot', () {
    const a = DeviceSpecs(connection: DeviceConnection(type: DeviceConnectionType.wifi, downKbps: 900));
    const b = DeviceSpecs(connection: DeviceConnection(type: DeviceConnectionType.wifi, downKbps: 50000, upKbps: 10));
    expect(sameSettledSpecs(a, b), isTrue);
    expect(a.connection, b.connection);
    final signal = DeviceSignal.fromEvent({DeviceProfileKeys.signalType: DeviceProfileKeys.cellularGeneration, DeviceProfileKeys.signalValue: '5g'})!;
    expect(applySignal(const DeviceLiveState(), signal)!.live.connection.generation, CellularGeneration.gen5);
  });

  group('on DeviceProfile.i', () {
    setUp(startKit);
    tearDown(stopKit);

    test('override(networkQuality:) reaches the presets', () {
      DeviceProfile.i.override(networkQuality: NetworkQuality.poor);
      expect(DeviceProfile.i.networkQuality, NetworkQuality.poor);
      expect(DeviceProfile.i.network.prefetch, isFalse);
      DeviceProfile.i.clearOverride();
      expect(DeviceProfile.i.network.prefetch, isTrue);
    });

    test('listeners hear only when the level moves, not per request', () async {
      var heard = 0;
      void listener() => heard++;
      DeviceProfile.i.addListener(listener);
      addTearDown(() => DeviceProfile.i.removeListener(listener));
      for (var n = 0; n < 10; n++) {
        DeviceProfile.i.reportNetworkSample(latency: Duration(milliseconds: 90 + n));
      }
      await Future<void>.delayed(Duration.zero);
      expect(DeviceProfile.i.networkQuality, NetworkQuality.excellent);
      expect(heard, 1);
    });
  });
}
