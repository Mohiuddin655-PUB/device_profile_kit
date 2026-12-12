import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/kit_harness.dart';

void main() {
  const rules = MotionRules();

  // The docs say heat only lowers the tier; this pins that it doesn't also stop motion the way battery saver does.
  test('a hot high-tier phone moves like a mid-tier one, not like one saving battery', () {
    final hot = stateOf(DeviceTier.high, live: const DeviceLiveState(thermal: DeviceThermal.hot));
    expect(hot.tier, DeviceTier.mid);
    expect(hot.motion, MotionLevel.full);
    expect(rules.modeFor(MotionClass.decorative, hot), MotionMode.full);
    expect(rules.modeFor(MotionClass.ambient, hot), MotionMode.reduced);
    final saving = stateOf(DeviceTier.high, live: const DeviceLiveState(powerSave: true));
    expect(rules.modeFor(MotionClass.decorative, saving), MotionMode.still);
    expect(rules.modeFor(MotionClass.ambient, saving), MotionMode.still);
  });
}
