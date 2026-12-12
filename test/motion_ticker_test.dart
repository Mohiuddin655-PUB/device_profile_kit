import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_animation.dart';
import 'support/kit_harness.dart';

const Duration frame8 = Duration(milliseconds: 8);

Future<void> pumpFrames(WidgetTester tester, int count) async {
  for (var n = 0; n < count; n++) {
    await tester.pump(frame8);
  }
}

void main() {
  setUp(startKit);
  tearDown(stopKit);

  testWidgets('runs every frame while full, fewer while reduced, none while still', (tester) async {
    DeviceProfile.i.override(tier: DeviceTier.high);
    final ticks = <Duration>[];
    final clock = createMotionTicker(tester, MotionClass.ambient, ticks.add, watch: false)..start();
    await pumpFrames(tester, 30);
    expect(ticks.length, greaterThanOrEqualTo(29));
    ticks.clear();
    // Mid tier: ambient motion is reduced to 30 fps.
    DeviceProfile.i.override(tier: DeviceTier.mid);
    expect(clock.mode, MotionMode.reduced);
    await pumpFrames(tester, 30);
    expect(ticks.length, inInclusiveRange(6, 10), reason: "240 ms at 30 fps");
    ticks.clear();
    DeviceProfile.i.override(tier: DeviceTier.low);
    expect(clock.mode, MotionMode.still);
    expect(clock.isAnimating, isFalse);
    await pumpFrames(tester, 30);
    expect(ticks, isEmpty);
    clock.dispose();
  });

  testWidgets('starts again by itself, and its time carries on from where it stopped', (tester) async {
    DeviceProfile.i.override(tier: DeviceTier.high);
    final ticks = <Duration>[];
    final clock = MotionTicker(tester, MotionClass.ambient, ticks.add, watch: false)..start();
    await pumpFrames(tester, 10);
    final before = ticks.last;
    DeviceProfile.i.override(tier: DeviceTier.low);
    await tester.pump(const Duration(seconds: 5));
    DeviceProfile.i.override(tier: DeviceTier.high);
    expect(clock.isAnimating, isTrue);
    await pumpFrames(tester, 10);
    expect(ticks.last, greaterThan(before));
    expect(ticks.last, lessThan(before + const Duration(seconds: 1)), reason: 'still time is not counted');
    clock.dispose();
  });

  testWidgets('start while still waits; stop keeps it stopped', (tester) async {
    DeviceProfile.i.override(tier: DeviceTier.low);
    var ticks = 0;
    final clock = MotionTicker(tester, MotionClass.decorative, (_) => ticks++, watch: false)..start();
    expect(clock.isStarted, isTrue);
    await pumpFrames(tester, 5);
    expect(ticks, 0);
    clock.stop();
    DeviceProfile.i.override(tier: DeviceTier.high);
    await pumpFrames(tester, 5);
    expect(ticks, 0);
    clock.dispose();
  });

  testWidgets('the watchdog cuts it, and its modeListenable says so', (tester) async {
    MotionWatchdog.i
      ..config = const MotionWatchdogConfig(enabled: true)
      ..clock = () => 0;
    DeviceProfile.i.override(tier: DeviceTier.high);
    final heard = <MotionMode>[];
    final wave = MotionTicker(tester, MotionClass.heavy, (_) {}, label: 'voice_wave')..start();
    wave.modeListenable.addListener(() => heard.add(wave.mode));
    MotionWatchdog.i.addTimingsForTest(frames(60, slowShare: 1));
    expect(heard, [MotionMode.reduced]);
    expect(MotionWatchdog.i.report, {'voice_wave': 'reduced'});
    wave.dispose();
    MotionWatchdog.i.resetForTest();
  });
}
