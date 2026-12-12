import 'dart:async';

import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_animation.dart';

const Duration minute = Duration(minutes: 1);
const Duration tick = Duration(seconds: 1);

MotionWatchdog get dog => MotionWatchdog.i;

// Slow frames while [target] runs, enough to judge it once.
void cut(FakeAnimation target) => dog.addTimingsForTest(frames(60, slowShare: 1));

void main() {
  // Test frames are stamped from 0, so runs are too.
  setUp(() {
    dog
      ..config = const MotionWatchdogConfig(enabled: true, recoverAfter: minute, maxRecoverAfter: Duration(minutes: 3))
      ..clock = () => 0;
  });
  tearDown(dog.resetForTest);

  testWidgets('a cut animation tries again after recoverAfter', (tester) async {
    final confetti = FakeAnimation('confetti');
    dog.watch(confetti);
    cut(confetti);
    await tester.pump(minute - tick);
    expect(confetti.caps, [MotionMode.reduced]);
    await tester.pump(tick);
    expect(confetti.caps, [MotionMode.reduced, MotionMode.full]);
    expect(dog.report, isEmpty);
    dog.resetForTest();
  });

  testWidgets('from still it steps up one level at a time', (tester) async {
    final confetti = FakeAnimation('confetti');
    dog.watch(confetti);
    cut(confetti);
    cut(confetti);
    expect(confetti.caps, [MotionMode.reduced, MotionMode.still]);
    // Second cut: twice the wait, then one more recoverAfter for the last step.
    await tester.pump(minute * 2);
    expect(confetti.caps.last, MotionMode.reduced);
    await tester.pump(minute);
    expect(confetti.caps.last, MotionMode.full);
    dog.resetForTest();
  });

  testWidgets('each new cut doubles the wait, up to maxRecoverAfter', (tester) async {
    final confetti = FakeAnimation('confetti');
    dog.watch(confetti);
    for (final wait in [minute, minute * 2, minute * 3, minute * 3]) {
      cut(confetti);
      expect(confetti.caps.last, MotionMode.reduced);
      await tester.pump(wait - tick);
      expect(confetti.caps.last, MotionMode.reduced, reason: 'still waiting $wait');
      await tester.pump(tick);
      expect(confetti.caps.last, MotionMode.full, reason: 'back after $wait');
    }
    dog.resetForTest();
  });

  testWidgets('a MotionController that makes frames slow is cut back by itself', (tester) async {
    final waves = MotionController(kind: MotionClass.decorative, vsync: const TestVSync(), duration: minute, debugLabel: 'waves');
    unawaited(waves.loop());
    expect(waves.mode, MotionMode.full);
    dog.addTimingsForTest(frames(60, slowShare: 1));
    expect(waves.mode, MotionMode.reduced);
    expect(dog.report, {'waves': 'reduced'});
    dog.addTimingsForTest(frames(60, slowShare: 1));
    expect(waves.mode, MotionMode.still);
    expect(waves.isAnimating, isFalse);
    waves.dispose();
    expect(dog.report, isEmpty);
  });
}
