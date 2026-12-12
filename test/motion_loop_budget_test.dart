import 'dart:async';

import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_animation.dart';
import 'support/kit_harness.dart';

const Duration run = Duration(milliseconds: 500);

MotionController waves(WidgetTester tester, {String? label}) =>
    MotionController(kind: MotionClass.decorative, vsync: tester, duration: run, budget: 'confetti', debugLabel: label, watch: label != null);

void main() {
  setUp(() => startKit(budget: const DeviceBudgetPreset(loads: {'confetti': DeviceLoad(share: 20, priority: 50)})));
  tearDown(stopKit);

  testWidgets('a loop started while still takes no room', (tester) async {
    DeviceProfile.i.override(tier: DeviceTier.low);
    final loop = waves(tester);
    unawaited(loop.loop());
    expect(DeviceBudget.i.report, isEmpty);
    loop.dispose();
  });

  testWidgets('a loop gives its room back while still and takes it again when it resumes', (tester) async {
    DeviceProfile.i.override(tier: DeviceTier.high);
    final loop = waves(tester);
    unawaited(loop.loop());
    expect(DeviceBudget.i.report, {'confetti': 'full'});
    DeviceProfile.i.override(tier: DeviceTier.high, powerSave: true);
    expect(loop.mode, MotionMode.still);
    expect(DeviceBudget.i.report, isEmpty);
    DeviceProfile.i.override(tier: DeviceTier.high);
    expect(DeviceBudget.i.report, {'confetti': 'full'});
    expect(loop.isAnimating, isTrue);
    loop.dispose();
  });

  testWidgets('a play started while still takes no room', (tester) async {
    DeviceProfile.i.override(tier: DeviceTier.low);
    final once = waves(tester);
    unawaited(once.play());
    expect(DeviceBudget.i.report, isEmpty);
    DeviceProfile.i.override(tier: DeviceTier.high);
    expect(DeviceBudget.i.report, isEmpty, reason: 'a play run that rested is over');
    once.dispose();
  });

  testWidgets('a loop the watchdog stops gives its room back', (tester) async {
    MotionWatchdog.i
      ..config = const MotionWatchdogConfig(enabled: true)
      ..clock = () => 0;
    DeviceProfile.i.override(tier: DeviceTier.high);
    final loop = waves(tester, label: 'budget_waves');
    unawaited(loop.loop());
    expect(DeviceBudget.i.report, {'confetti': 'full'});
    MotionWatchdog.i
      ..addTimingsForTest(frames(60, slowShare: 1))
      ..addTimingsForTest(frames(60, slowShare: 1));
    expect(loop.mode, MotionMode.still);
    expect(DeviceBudget.i.report, isEmpty);
    loop.dispose();
    MotionWatchdog.i.resetForTest();
  });
}
