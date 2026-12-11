import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:flutter_test/flutter_test.dart';

const int _mb = 1024 * 1024;

// What a phone reports: about half a GB under the size it was sold with.
int reported(int soldGb) => soldGb * 1024 * _mb - 300 * _mb;

DeviceSpecs android({required int ram, int cpu = 2200, int sdk = 30, bool lowRam = false, int mpc = 0}) => DeviceSpecs(
  platform: DeviceProfileKeys.platformAndroid,
  totalRamBytes: ram,
  cpuMaxFreqMhz: cpu,
  sdkInt: sdk,
  lowRamDevice: lowRam,
  mediaPerformanceClass: mpc,
);

DeviceSpecs ios(int ram) => DeviceSpecs(platform: DeviceProfileKeys.platformIos, totalRamBytes: ram);

void main() {
  const rules = DeviceTierRules();

  group('Android', () {
    test('the low-RAM flag makes any phone low', () {
      expect(rules.classify(android(ram: reported(8), cpu: 3000, sdk: 34, lowRam: true)), DeviceTier.low);
    });

    test('RAM under the 3 GB threshold is always low', () {
      expect(rules.classify(android(ram: reported(2), cpu: 3000, sdk: 34)), DeviceTier.low);
      expect(rules.classify(android(ram: 2560 * _mb - 1, cpu: 3000, sdk: 34)), DeviceTier.low);
      expect(rules.classify(android(ram: 2560 * _mb, cpu: 3000, sdk: 34)), DeviceTier.mid);
    });

    test('RAM scores 0, 1 or 2 from the reported 3, 4 and 6 GB sizes', () {
      // cpu 1 + sdk 1 = 2 before RAM, so RAM alone moves it across low, mid and high.
      expect(rules.classify(android(ram: reported(3), sdk: 29)), DeviceTier.low);
      expect(rules.classify(android(ram: reported(4), sdk: 29)), DeviceTier.mid);
      expect(rules.classify(android(ram: 3584 * _mb - 1, sdk: 29)), DeviceTier.low);
      expect(rules.classify(android(ram: reported(6), sdk: 31)), DeviceTier.high);
      expect(rules.classify(android(ram: 5632 * _mb - 1, sdk: 31)), DeviceTier.mid);
    });

    test('CPU clock scores 0 under 2000 MHz, 1 under 2600 and 2 above', () {
      expect(rules.classify(android(ram: reported(4), cpu: 1999, sdk: 29)), DeviceTier.low);
      expect(rules.classify(android(ram: reported(4), cpu: 2000, sdk: 29)), DeviceTier.mid);
      expect(rules.classify(android(ram: reported(4), cpu: 2600, sdk: 31)), DeviceTier.high);
    });

    test('an unknown clock (0) scores in the middle, not at the bottom', () {
      expect(rules.classify(android(ram: reported(4), cpu: 0, sdk: 29)), DeviceTier.mid);
      expect(rules.classify(android(ram: reported(4), cpu: 1500, sdk: 29)), DeviceTier.low);
    });

    test('SDK scores 0 under 28, 1 under 31 and 2 from 31', () {
      expect(rules.classify(android(ram: reported(6), cpu: 1500, sdk: 27)), DeviceTier.low);
      expect(rules.classify(android(ram: reported(6), cpu: 1500, sdk: 28)), DeviceTier.mid);
      expect(rules.classify(android(ram: reported(6), cpu: 2000, sdk: 30)), DeviceTier.mid);
      expect(rules.classify(android(ram: reported(6), cpu: 2000, sdk: 31)), DeviceTier.high);
    });

    test('the media performance class only lifts the scored tier', () {
      final weak = android(ram: reported(3), cpu: 1500, sdk: 27);
      expect(rules.classify(weak), DeviceTier.low);
      expect(rules.classify(android(ram: reported(3), cpu: 1500, sdk: 27, mpc: 31)), DeviceTier.mid);
      expect(rules.classify(android(ram: reported(3), cpu: 1500, sdk: 27, mpc: 33)), DeviceTier.high);
      expect(rules.classify(android(ram: reported(4), sdk: 29, mpc: 31)), DeviceTier.mid);
      expect(rules.classify(android(ram: reported(8), cpu: 3000, sdk: 34, mpc: 31)), DeviceTier.high);
    });
  });

  group('iOS', () {
    test('RAM alone decides: under 3 GB low, under 4 GB mid, else high', () {
      expect(rules.classify(ios(reported(2))), DeviceTier.low);
      expect(rules.classify(ios(reported(3))), DeviceTier.mid);
      expect(rules.classify(ios(reported(4))), DeviceTier.high);
      expect(rules.classify(ios(2560 * _mb)), DeviceTier.mid);
      expect(rules.classify(ios(3584 * _mb)), DeviceTier.high);
    });
  });

  test('unknown RAM (0) is mid on every platform', () {
    expect(rules.classify(const DeviceSpecs()), DeviceTier.mid);
    expect(rules.classify(android(ram: 0, lowRam: true)), DeviceTier.mid);
    expect(rules.classify(ios(0)), DeviceTier.mid);
  });
}
