import 'dart:async';
import 'dart:ui';

import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_animation.dart';
import 'support/kit_harness.dart';

MotionWatchdog get dog => MotionWatchdog.i;

int _now = 0;

// [count] frames one after another from [from] µs, 20 ms apart; the first [slowShare] of them slow.
List<FrameTiming> framesFrom(int from, int count, {double slowShare = 0}) => [
  for (var n = 0; n < count; n++) frameAt(from + n * 20000, n < count * slowShare ? slow : fast),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    _now = 0;
    dog
      ..config = const MotionWatchdogConfig(enabled: true)
      ..clock = () => _now;
  });
  tearDown(dog.resetForTest);

  test('of two that always run together, only the heavier kind is cut', () {
    final glow = FakeAnimation('glow', kind: MotionClass.decorative);
    final video = FakeAnimation('video');
    dog
      ..watch(glow)
      ..watch(video)
      ..addTimingsForTest(framesFrom(0, 60, slowShare: 1));
    expect(video.caps, [MotionMode.reduced]);
    expect(glow.caps, isEmpty);
  });

  test('of two of the same kind always together, the one started last is cut', () {
    final first = FakeAnimation('first');
    dog.watch(first);
    _now = 5;
    final second = FakeAnimation('second');
    dog
      ..watch(second)
      ..addTimingsForTest(framesFrom(10, 60, slowShare: 1));
    expect(second.caps, [MotionMode.reduced]);
    expect(first.caps, isEmpty);
  });

  test('one smooth alone is not blamed for the other that is slow alone', () {
    final light = FakeAnimation('light');
    final heavy = FakeAnimation('heavy')..isAnimating = false;
    dog
      ..watch(light)
      ..watch(heavy)
      // Light runs alone, smooth.
      ..addTimingsForTest(framesFrom(0, 30));
    _now = 700000;
    heavy.isAnimating = true;
    light.isAnimating = false;
    // Next batch: the sample stops light and starts heavy at 0.7 s; heavy alone is slow.
    dog.addTimingsForTest(framesFrom(800000, 60, slowShare: 1));
    expect(heavy.caps, [MotionMode.reduced]);
    expect(light.caps, isEmpty);
  });

  test('mostly together: blamed only if frames are smooth when the others run without it', () {
    final culprit = FakeAnimation('culprit', kind: MotionClass.decorative);
    final bystander = FakeAnimation('bystander')..isAnimating = false;
    dog
      ..watch(culprit)
      ..watch(bystander);
    // Bystander (the heavier kind) alone: smooth.
    _now = 0;
    culprit.isAnimating = false;
    bystander.isAnimating = true;
    dog.addTimingsForTest(framesFrom(0, 20));
    // Both together: slow.
    _now = 500000;
    culprit.isAnimating = true;
    dog.addTimingsForTest(framesFrom(600000, 60, slowShare: 1));
    expect(culprit.caps, [MotionMode.reduced]);
    expect(bystander.caps, isEmpty);
  });

  test('a frame that began before the animation started does not count for it', () {
    _now = 30000;
    final confetti = FakeAnimation('confetti');
    dog
      ..watch(confetti)
      // Each frame spans 0 to 40 ms, across the run's start at 30 ms.
      ..addTimingsForTest([for (var n = 0; n < 60; n++) frameAt(0, slow)]);
    expect(confetti.caps, isEmpty);
    dog.addTimingsForTest(framesFrom(40000, 60, slowShare: 1));
    expect(confetti.caps, [MotionMode.reduced]);
  });

  test('frames after markRunning(false) do not count for it', () {
    final confetti = FakeAnimation('confetti');
    dog.watch(confetti);
    _now = 100000;
    // Told it stopped, though it still says it animates until the next batch is sampled.
    dog.markRunning(confetti, running: false);
    confetti.isAnimating = false;
    dog.addTimingsForTest(framesFrom(200000, 60, slowShare: 1));
    expect(confetti.caps, isEmpty);
  });

  testWidgets('a MotionController marks its own start and stop', (tester) async {
    final waves = MotionController(kind: MotionClass.decorative, vsync: tester, duration: const Duration(seconds: 1), debugLabel: 'waves');
    _now = 0;
    unawaited(waves.play());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    _now = 10000000;
    await tester.pump(const Duration(seconds: 2));
    expect(waves.isAnimating, isFalse);
    // Not animating when the timings arrive, so only its own marks can place these frames inside its run.
    dog.addTimingsForTest(framesFrom(1000, 60, slowShare: 1));
    expect(waves.mode, MotionMode.reduced);
    // After its stop, frames are not its.
    dog.addTimingsForTest(framesFrom(10000001, 60, slowShare: 1));
    expect(waves.mode, MotionMode.reduced);
    waves.dispose();
  });

  testWidgets('12 ms frames at 120 Hz are not slow by default', (tester) async {
    tester.view.display.refreshRate = 120;
    addTearDown(tester.view.display.resetRefreshRate);
    final confetti = FakeAnimation('confetti');
    dog
      ..watch(confetti)
      ..addTimingsForTest([for (var n = 0; n < 60; n++) frameAt(n * 20000, const Duration(milliseconds: 12))]);
    expect(confetti.caps, isEmpty);
  });
}
