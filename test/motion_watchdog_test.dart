import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_animation.dart';
import 'support/kit_harness.dart';

MotionWatchdog get dog => MotionWatchdog.i;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Test frames are stamped from 0, so runs are too.
  setUp(() {
    dog
      ..config = const MotionWatchdogConfig(enabled: true)
      ..clock = () => 0;
  });
  tearDown(dog.resetForTest);

  test('an animation running through slow frames is cut full, reduced, then still', () {
    final confetti = FakeAnimation('confetti');
    final capped = <MotionMode>[];
    dog
      ..onCap = ((target, cap) => capped.add(cap))
      ..watch(confetti)
      ..addTimingsForTest(frames(60, slowShare: 0.5));
    expect(confetti.caps, [MotionMode.reduced]);
    expect(dog.report, {'confetti': 'reduced'});
    dog.addTimingsForTest(frames(60, slowShare: 0.5));
    expect(confetti.caps, [MotionMode.reduced, MotionMode.still]);
    expect(capped, confetti.caps);
    expect(dog.report, {'confetti': 'still'});
  });

  test('it is judged only once it ran minFrames', () {
    final confetti = FakeAnimation('confetti');
    dog
      ..watch(confetti)
      ..addTimingsForTest(frames(59, slowShare: 1));
    expect(confetti.caps, isEmpty);
    dog.addTimingsForTest(frames(1, slowShare: 1));
    expect(confetti.caps, [MotionMode.reduced]);
  });

  test('a few slow frames, under slowFrameRatio, are not cut', () {
    final confetti = FakeAnimation('confetti');
    dog
      ..watch(confetti)
      ..addTimingsForTest(frames(60, slowShare: 0.3))
      ..addTimingsForTest(frames(60, slowShare: 0.2));
    expect(confetti.caps, isEmpty);
  });

  test('a slow raster counts as much as a slow build', () {
    final confetti = FakeAnimation('confetti');
    dog
      ..watch(confetti)
      ..addTimingsForTest([for (var n = 0; n < 60; n++) frame(fast, raster: slow)]);
    expect(confetti.caps, [MotionMode.reduced]);
  });

  test('a page slow anyway does not get its animation blamed', () {
    final confetti = FakeAnimation('confetti')..isAnimating = false;
    dog
      ..watch(confetti)
      ..addTimingsForTest(frames(100, slowShare: 0.4));
    confetti.isAnimating = true;
    dog.addTimingsForTest(frames(60, slowShare: 0.5));
    expect(confetti.caps, isEmpty);
  });

  test('against a fast baseline the same frames do blame it', () {
    final confetti = FakeAnimation('confetti')..isAnimating = false;
    dog
      ..watch(confetti)
      ..addTimingsForTest(frames(100));
    confetti.isAnimating = true;
    dog.addTimingsForTest(frames(60, slowShare: 0.5));
    expect(confetti.caps, [MotionMode.reduced]);
  });

  test('only the animation running is judged', () {
    final busy = FakeAnimation('busy');
    final idle = FakeAnimation('idle')..isAnimating = false;
    dog
      ..watch(busy)
      ..watch(idle)
      ..addTimingsForTest(frames(60, slowShare: 1));
    expect(busy.caps, [MotionMode.reduced]);
    expect(idle.caps, isEmpty);
  });

  test('classes not in kinds are not watched', () {
    final sheet = FakeAnimation('sheet', kind: MotionClass.essential);
    final press = FakeAnimation('press', kind: MotionClass.feedback);
    final glow = FakeAnimation('glow', kind: MotionClass.decorative);
    dog.config = const MotionWatchdogConfig(enabled: true, kinds: {MotionClass.heavy});
    dog
      ..watch(sheet)
      ..watch(press)
      ..watch(glow)
      ..addTimingsForTest(frames(60, slowShare: 1));
    expect([sheet.caps, press.caps, glow.caps], [isEmpty, isEmpty, isEmpty]);
  });

  test('a disabled config does nothing', () {
    dog.config = const MotionWatchdogConfig(enabled: false);
    final confetti = FakeAnimation('confetti');
    dog
      ..watch(confetti)
      ..addTimingsForTest(frames(120, slowShare: 1));
    expect(confetti.caps, isEmpty);
    expect(dog.report, isEmpty);
  });

  test('unwatch forgets the animation', () {
    final confetti = FakeAnimation('confetti');
    dog
      ..watch(confetti)
      ..unwatch(confetti)
      ..addTimingsForTest(frames(60, slowShare: 1));
    expect(confetti.caps, isEmpty);
  });
}
