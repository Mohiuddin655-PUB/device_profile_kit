import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/kit_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const preset = DeviceBudgetPreset();

  DeviceProfileState live(DeviceLiveState live, {DeviceTier tier = DeviceTier.high}) => stateOf(tier, live: live);

  test('capacity is 40, 70 and 100 percent by tier', () {
    expect([for (final t in DeviceTier.values) preset.capacityFor(stateOf(t))], [40, 70, 100]);
  });

  test('heat counts through the lower tier', () {
    expect(preset.capacityFor(live(const DeviceLiveState(thermal: DeviceThermal.hot))), 70);
  });

  test('battery saver takes 15 points off', () {
    expect(preset.capacityFor(live(const DeviceLiveState(powerSave: true))), 85);
  });

  test('a low battery takes 10 points off only while not charging', () {
    expect(preset.capacityFor(live(const DeviceLiveState(battery: DeviceBattery(level: 0.1)))), 90);
    expect(preset.capacityFor(live(const DeviceLiveState(battery: DeviceBattery(level: 0.1, charging: true)))), 100);
    expect(preset.capacityFor(live(const DeviceLiveState(battery: DeviceBattery(level: 0.5)))), 100);
    expect(preset.capacityFor(live(const DeviceLiveState(battery: DeviceBattery()))), 100);
  });

  test('data saver takes points off only when its cut is set', () {
    const saving = DeviceLiveState(connection: DeviceConnection(dataSaver: true));
    expect(preset.capacityFor(live(saving)), 100);
    expect(const DeviceBudgetPreset(dataSaverCut: 20).capacityFor(live(saving)), 80);
  });

  test('cuts add up and never go below 0', () {
    const all = DeviceLiveState(powerSave: true, battery: DeviceBattery(level: 0.05), connection: DeviceConnection(dataSaver: true));
    expect(const DeviceBudgetPreset(dataSaverCut: 10).capacityFor(live(all, tier: DeviceTier.low)), 5);
    expect(const DeviceBudgetPreset(dataSaverCut: 30).capacityFor(live(all, tier: DeviceTier.low)), 0);
  });

  test('DeviceLoad reduces to half its share unless told otherwise', () {
    expect(const DeviceLoad(share: 30, priority: 50).lightShare, 15);
    expect(const DeviceLoad(share: 30, priority: 50, reducedShare: 0).lightShare, 0);
    expect(const DeviceLoad(share: 30, priority: 100).essential, isTrue);
  });
}
