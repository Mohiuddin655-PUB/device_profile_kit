import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/kit_harness.dart';

const pageSize = DeviceKey<int>('page_size', DeviceValue(low: 20, mid: 40, high: 80));
const wallpaper = DeviceKey<bool>('wallpaper_video', DeviceRule(minTier: DeviceTier.high));

void main() {
  group('DeviceRule', () {
    test('allows only between minTier and maxTier', () {
      const rule = DeviceRule(minTier: DeviceTier.mid, maxTier: DeviceTier.mid);
      expect([for (final t in DeviceTier.values) rule.resolve(stateOf(t))], [false, true, false]);
    });

    test('each off-condition turns it off only while it holds', () {
      final high = stateOf(DeviceTier.high);
      DeviceProfileState live(DeviceLiveState l) => stateOf(DeviceTier.high, live: l);
      expect(const DeviceRule(offOnPowerSave: true).resolve(live(const DeviceLiveState(powerSave: true))), isFalse);
      expect(const DeviceRule(offWhenHot: true).resolve(live(const DeviceLiveState(thermal: DeviceThermal.warm))), isTrue);
      expect(const DeviceRule(offWhenHot: true).resolve(live(const DeviceLiveState(thermal: DeviceThermal.hot))), isFalse);
      expect(const DeviceRule(offOnMetered: true).resolve(live(const DeviceLiveState(connection: DeviceConnection(metered: true)))), isFalse);
      expect(const DeviceRule(offOnDataSaver: true).resolve(live(const DeviceLiveState(connection: DeviceConnection(dataSaver: true)))), isFalse);
      expect(const DeviceRule(offOnReduceMotion: true).resolve(live(const DeviceLiveState(reduceMotion: true))), isFalse);
      expect(const DeviceRule(offOnPowerSave: true, offWhenHot: true, offOnMetered: true).resolve(high), isTrue);
    });

    test('low battery turns it off only while draining and known', () {
      const rule = DeviceRule(offOnLowBattery: true, lowBatteryLevel: 0.2);
      DeviceProfileState battery(double level, {bool charging = false}) => stateOf(
        DeviceTier.high,
        live: DeviceLiveState(
          battery: DeviceBattery(level: level, charging: charging),
        ),
      );
      expect(rule.resolve(battery(0.1)), isFalse);
      expect(rule.resolve(battery(0.1, charging: true)), isTrue);
      expect(rule.resolve(battery(0.5)), isTrue);
      expect(rule.resolve(battery(-1)), isTrue);
    });

    test('when is asked last', () {
      expect(DeviceRule(when: (s) => s.tier == DeviceTier.high).resolve(stateOf(DeviceTier.high)), isTrue);
      expect(DeviceRule(when: (s) => false).resolve(stateOf(DeviceTier.high)), isFalse);
    });
  });

  test('DeviceValue and pick give the tier value, mid falling back to low', () {
    const value = DeviceValue(low: 1, high: 3);
    expect([for (final t in DeviceTier.values) value.resolve(stateOf(t))], [1, 1, 3]);
    expect(stateOf(DeviceTier.mid).pick(low: 'a', mid: 'b', high: 'c'), 'b');
  });

  group('through DeviceProfile.i', () {
    setUp(startKit);
    tearDown(stopKit);

    test('starts on the mid defaults when the native side gives nothing', () {
      expect(DeviceProfile.i.isInitialized, isTrue);
      expect(DeviceProfile.i.tier, DeviceTier.mid);
      expect(DeviceProfile.i.pick(low: 1, mid: 2, high: 3), 2);
    });

    test('override(tier) moves pick, check and valueOf, and clearOverride undoes it', () {
      DeviceProfile.i.override(tier: DeviceTier.high);
      expect(DeviceProfile.i.pick(low: 1, high: 3), 3);
      expect(DeviceProfile.i.check(wallpaper), isTrue);
      expect(DeviceProfile.i.valueOf(pageSize), 80);
      DeviceProfile.i.override(tier: DeviceTier.low);
      expect(DeviceProfile.i.check(wallpaper), isFalse);
      expect(DeviceProfile.i.valueOf(pageSize), 20);
      DeviceProfile.i.clearOverride();
      expect(DeviceProfile.i.tier, DeviceTier.mid);
    });

    test('override(powerSave) cuts motion, particles and autoplay', () {
      DeviceProfile.i.override(tier: DeviceTier.high, powerSave: true);
      expect(DeviceProfile.i.value.live.powerSave, isTrue);
      expect(DeviceProfile.i.motion, MotionLevel.reduced);
      expect(DeviceProfile.i.allows(DeviceFeature.particles), isFalse);
      expect(DeviceProfile.i.check(const DeviceRule(offOnPowerSave: true)), isFalse);
    });

    test('override(batteryLevel, charging) reaches battery rules', () {
      const rule = DeviceRule(offOnLowBattery: true);
      DeviceProfile.i.override(batteryLevel: 0.1);
      expect(DeviceProfile.i.check(rule), isFalse);
      DeviceProfile.i.override(batteryLevel: 0.1, charging: true);
      expect(DeviceProfile.i.check(rule), isTrue);
    });

    test('override(dataSaver) reaches data saver rules and presets', () {
      DeviceProfile.i.override(dataSaver: true);
      expect(DeviceProfile.i.check(const DeviceRule(offOnDataSaver: true)), isFalse);
      expect(DeviceProfile.i.network.prefetch, isFalse);
      expect(DeviceProfile.i.media.autoplayVideo, isFalse);
    });

    test('setKeys replaces a key by name and tells listeners', () {
      var told = 0;
      void listener() => told++;
      DeviceProfile.i.addListener(listener);
      DeviceProfile.i.setKeys({'page_size': const DeviceValue(low: 10, high: 50)});
      DeviceProfile.i.removeListener(listener);
      expect(told, 1);
      expect(DeviceProfile.i.valueOf(pageSize), 10);
      DeviceProfile.i.setKeys(const {}, replace: true);
      expect(DeviceProfile.i.valueOf(pageSize), 40);
    });

    test('a replacement of the wrong type asserts in debug', () {
      DeviceProfile.i.setKeys({'page_size': const DeviceValue(low: 'x', high: 'y')});
      expect(() => DeviceProfile.i.valueOf(pageSize), throwsA(isA<AssertionError>()));
    });
  });
}
