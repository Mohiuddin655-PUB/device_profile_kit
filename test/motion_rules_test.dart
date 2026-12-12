import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:flutter_test/flutter_test.dart';

const MotionMode still = MotionMode.still;
const MotionMode reduced = MotionMode.reduced;
const MotionMode full = MotionMode.full;

// Columns: essential, feedback, decorative, ambient, heavy.
const Map<MotionLevel, Map<DeviceTier, List<MotionMode>>> expected = {
  MotionLevel.full: {
    DeviceTier.low: [reduced, full, still, still, still],
    DeviceTier.mid: [full, full, full, reduced, reduced],
    DeviceTier.high: [full, full, full, full, full],
  },
  // Battery saver: looks-only motion stops, heavy motion is cut back one step. Heat only lowers the tier.
  MotionLevel.reduced: {
    DeviceTier.low: [reduced, full, still, still, still],
    DeviceTier.mid: [full, full, still, still, reduced],
    DeviceTier.high: [full, full, still, still, reduced],
  },
  MotionLevel.off: {
    DeviceTier.low: [still, still, still, still, still],
    DeviceTier.mid: [still, still, still, still, still],
    DeviceTier.high: [still, still, still, still, still],
  },
};

void main() {
  const rules = MotionRules();
  const second = Duration(seconds: 1);

  for (final level in MotionLevel.values) {
    for (final tier in DeviceTier.values) {
      test('modeFor on ${tier.name} tier with ${level.name} motion', () {
        final state = DeviceProfileState(tier: tier, motion: level);
        final modes = [for (final kind in MotionClass.values) rules.modeFor(kind, state)];
        expect(modes, expected[level]![tier]);
      });
    }
  }

  test('durationFor follows the mode: zero when still, half when a reduced essential one', () {
    const low = DeviceProfileState(tier: DeviceTier.low);
    expect(rules.durationFor(MotionClass.essential, second, low), second * 0.5);
    expect(rules.durationFor(MotionClass.feedback, second, low), second);
    expect(rules.durationFor(MotionClass.decorative, second, low), Duration.zero);
    const mid = DeviceProfileState();
    expect(rules.durationFor(MotionClass.ambient, second, mid), second);
    const off = DeviceProfileState(tier: DeviceTier.high, motion: MotionLevel.off);
    expect(rules.durationFor(MotionClass.essential, second, off), Duration.zero);
  });

  test('durationForMode shortens only essential and feedback motion when reduced', () {
    for (final kind in MotionClass.values) {
      expect(rules.durationForMode(kind, still, second), Duration.zero, reason: kind.name);
      expect(rules.durationForMode(kind, full, second), second, reason: kind.name);
      final shorter = kind == MotionClass.essential || kind == MotionClass.feedback;
      expect(rules.durationForMode(kind, reduced, second), shorter ? second * 0.5 : second, reason: kind.name);
    }
  });

  test('a custom factor and a class left out of a table', () {
    const custom = MotionRules(low: {}, reducedDurationFactor: 0.25);
    expect(custom.modeFor(MotionClass.heavy, const DeviceProfileState(tier: DeviceTier.low)), full);
    expect(custom.durationForMode(MotionClass.essential, reduced, second), second * 0.25);
  });
}
