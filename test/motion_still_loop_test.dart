import 'dart:async';

import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:flutter/animation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/kit_harness.dart';

const Duration run = Duration(milliseconds: 400);

void main() {
  setUp(startKit);
  tearDown(stopKit);

  group('repeat while still', () {
    testWidgets('a MotionController keeps a real duration and rests, then loops when allowed', (tester) async {
      DeviceProfile.i.override(tier: DeviceTier.low);
      final waves = MotionController(kind: MotionClass.decorative, vsync: tester, duration: run, watch: false);
      expect(waves.mode, MotionMode.still);
      expect(waves.duration, run);
      unawaited(waves.repeat());
      expect(waves.isAnimating, isFalse);
      expect(waves.value, 1);
      await tester.pump(run);
      expect(tester.takeException(), isNull);
      DeviceProfile.i.override(tier: DeviceTier.high);
      expect(waves.isAnimating, isTrue, reason: 'repeat goes the way of loop, so it starts again by itself');
      waves.dispose();
    });

    testWidgets('a forward called by hand while still settles on the still frame', (tester) async {
      DeviceProfile.i.override(tier: DeviceTier.low);
      final glow = MotionController(kind: MotionClass.decorative, vsync: tester, duration: run, value: 0, watch: false);
      unawaited(glow.forward());
      expect(glow.isAnimating, isFalse);
      expect(glow.value, 1);
      glow.dispose();
    });

    testWidgets('an attached controller can repeat while still', (tester) async {
      DeviceProfile.i.override(tier: DeviceTier.low);
      final controller = AnimationController(vsync: tester, duration: run);
      final attachment = controller.attachMotion(MotionClass.ambient, watch: false, repeats: true);
      expect(controller.duration, run);
      unawaited(controller.repeat());
      // A plain repeat reports its status before its ticker starts, so it settles on its first frame.
      await tester.pump();
      expect(controller.isAnimating, isFalse);
      expect(controller.value, 1);
      await tester.pump(run);
      expect(tester.takeException(), isNull);
      attachment.detach();
      controller.dispose();
    });

    testWidgets('a plain controller sized with motionLoop can repeat while still', (tester) async {
      DeviceProfile.i.override(tier: DeviceTier.low);
      expect(run.motion(MotionClass.decorative), Duration.zero, reason: 'one-off runs still skip to the end');
      expect(run.motionLoop(MotionClass.decorative), run);
      final controller = AnimationController(vsync: tester, duration: run.motionLoop(MotionClass.decorative));
      unawaited(controller.repeat());
      await tester.pump(run);
      expect(tester.takeException(), isNull);
      controller.dispose();
    });
  });

  group('a reduced loop keeps its period', () {
    testWidgets('loop keeps the period where play runs shorter', (tester) async {
      DeviceProfile.i.override(tier: DeviceTier.low);
      final dots = MotionController(kind: MotionClass.essential, vsync: tester, duration: run, watch: false);
      expect(dots.mode, MotionMode.reduced);
      unawaited(dots.loop());
      expect(dots.duration, run);
      unawaited(dots.play(from: 0));
      expect(dots.duration, run * 0.5);
      dots.dispose();
    });

    testWidgets('and repaints less often instead', (tester) async {
      DeviceProfile.i.override(tier: DeviceTier.low);
      final dots = MotionController(kind: MotionClass.essential, vsync: tester, duration: run, watch: false);
      var ticks = 0;
      dots.addListener(() => ticks++);
      unawaited(dots.loop());
      for (var n = 0; n < 60; n++) {
        await tester.pump(const Duration(milliseconds: 8));
      }
      expect(ticks, lessThan(40));
      expect(ticks, greaterThan(10));
      dots.dispose();
    });

    testWidgets('motionLoop and attached repeats keep it too', (tester) async {
      DeviceProfile.i.override(tier: DeviceTier.low);
      expect(run.motionLoop(MotionClass.essential), run);
      expect(run.motion(MotionClass.essential), run * 0.5);
      final controller = AnimationController(vsync: tester, duration: run);
      final attachment = controller.attachMotion(MotionClass.essential, watch: false, repeats: true);
      expect(controller.duration, run);
      attachment.detach();
      controller.dispose();
    });
  });

  test('rules: controller durations are never zero, loops keep their period', () {
    const rules = MotionRules();
    for (final kind in MotionClass.values) {
      expect(rules.controllerDurationForMode(kind, MotionMode.still, run), run);
      expect(rules.controllerDurationForMode(kind, MotionMode.reduced, run, loops: true), run);
    }
    expect(rules.controllerDurationForMode(MotionClass.essential, MotionMode.reduced, run), run * 0.5);
    expect(MotionRules.capsFrames(MotionClass.essential, MotionMode.reduced), isFalse);
    expect(MotionRules.capsFrames(MotionClass.essential, MotionMode.reduced, loops: true), isTrue);
    expect(MotionRules.capsFrames(MotionClass.heavy, MotionMode.full), isFalse);
    expect(MotionMode.full.atMost(MotionMode.reduced), MotionMode.reduced);
    expect(MotionMode.still.atMost(MotionMode.full), MotionMode.still);
  });
}
