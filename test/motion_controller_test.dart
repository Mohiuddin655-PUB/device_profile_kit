import 'dart:async';

import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:flutter/animation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/kit_harness.dart';

const Duration run = Duration(milliseconds: 500);

MotionController controller(MotionClass kind, {String? budget, double? stillValue}) =>
    MotionController(kind: kind, vsync: const TestVSync(), duration: run, budget: budget, stillValue: stillValue, watch: false);

void main() {
  setUp(() => startKit(budget: const DeviceBudgetPreset(loads: {'confetti': DeviceLoad(share: 20, priority: 50)})));
  tearDown(stopKit);

  testWidgets('play and loop rest on the still value while still', (tester) async {
    DeviceProfile.i.override(tier: DeviceTier.low);
    final waves = controller(MotionClass.decorative);
    expect(waves.mode, MotionMode.still);
    unawaited(waves.loop());
    expect(waves.isAnimating, isFalse);
    expect(waves.value, 1);
    final shimmer = controller(MotionClass.ambient, stillValue: 0.25);
    await shimmer.play();
    expect(shimmer.value, 0.25);
    expect(shimmer.isAnimating, isFalse);
    waves.dispose();
    shimmer.dispose();
  });

  testWidgets('a loop starts again by itself when the mode allows', (tester) async {
    DeviceProfile.i.override(tier: DeviceTier.low);
    final waves = controller(MotionClass.decorative);
    unawaited(waves.loop());
    expect(waves.isAnimating, isFalse);
    DeviceProfile.i.override(tier: DeviceTier.high);
    expect(waves.mode, MotionMode.full);
    expect(waves.isAnimating, isTrue);
    DeviceProfile.i.override(powerSave: true);
    expect(waves.isAnimating, isFalse);
    expect(waves.value, 1);
    waves.dispose();
  });

  testWidgets('a halted loop stays stopped when the mode changes', (tester) async {
    final waves = controller(MotionClass.decorative);
    unawaited(waves.loop());
    waves.halt();
    DeviceProfile.i.override(tier: DeviceTier.low);
    DeviceProfile.i.override(tier: DeviceTier.high);
    expect(waves.isAnimating, isFalse);
    waves.dispose();
  });

  testWidgets('a reduced essential animation runs shorter', (tester) async {
    DeviceProfile.i.override(tier: DeviceTier.low);
    final sheet = controller(MotionClass.essential);
    expect(sheet.mode, MotionMode.reduced);
    expect(sheet.duration, run * 0.5);
    DeviceProfile.i.override(tier: DeviceTier.high);
    expect(sheet.duration, run);
    sheet.dispose();
  });

  group('budget', () {
    testWidgets('a play run holds its room until it ends', (tester) async {
      final confetti = controller(MotionClass.feedback, budget: 'confetti');
      expect(DeviceBudget.i.report, isEmpty);
      unawaited(confetti.play());
      expect(DeviceBudget.i.report, {'confetti': 'full'});
      await tester.pump(run * 0.5);
      expect(DeviceBudget.i.report, {'confetti': 'full'});
      while (confetti.isAnimating) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(confetti.status, AnimationStatus.completed);
      expect(DeviceBudget.i.report, isEmpty);
      confetti.dispose();
    });

    testWidgets('a loop holds its room until halt', (tester) async {
      final confetti = controller(MotionClass.feedback, budget: 'confetti');
      unawaited(confetti.loop());
      await tester.pump(run * 3);
      expect(DeviceBudget.i.report, {'confetti': 'full'});
      confetti.halt();
      expect(DeviceBudget.i.report, isEmpty);
      confetti.dispose();
    });

    testWidgets('dispose gives the room back', (tester) async {
      final confetti = controller(MotionClass.feedback, budget: 'confetti');
      unawaited(confetti.loop());
      expect(DeviceBudget.i.used, 20);
      confetti.dispose();
      expect(DeviceBudget.i.report, isEmpty);
      expect(DeviceBudget.i.used, 0);
    });

    testWidgets('no room makes it rest on its still value', (tester) async {
      final hog = DeviceBudget.i.acquire('hog', load: const DeviceLoad(share: 70, priority: 90));
      final confetti = controller(MotionClass.feedback, budget: 'confetti');
      unawaited(confetti.loop());
      expect(confetti.mode, MotionMode.still);
      expect(confetti.isAnimating, isFalse);
      hog.release();
      // Slot listeners hear of the freed room a microtask later.
      await tester.pump();
      expect(confetti.mode, MotionMode.full);
      expect(confetti.isAnimating, isTrue);
      confetti.dispose();
    });
  });

  testWidgets('the 30 fps cap still delivers the last frame and status changes', (tester) async {
    // Mid tier: ambient motion is reduced, so it repaints at most 30 times a second.
    final shimmer = controller(MotionClass.ambient);
    expect(shimmer.mode, MotionMode.reduced);
    final values = <double>[];
    final statuses = <AnimationStatus>[];
    shimmer
      ..addListener(() => values.add(shimmer.value))
      ..addStatusListener(statuses.add);
    unawaited(shimmer.play());
    var frames = 0;
    while (shimmer.isAnimating) {
      await tester.pump(const Duration(milliseconds: 8));
      frames++;
    }
    expect(values.length, lessThan(frames));
    expect(values.last, 1);
    expect(statuses, [AnimationStatus.forward, AnimationStatus.completed]);
    shimmer.dispose();
  });
}
