import 'dart:async';

import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:flutter/animation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/kit_harness.dart';

const Duration run = Duration(milliseconds: 400);
const Duration stagger = Duration(milliseconds: 200);

void main() {
  setUp(startKit);
  tearDown(stopKit);

  testWidgets('motionDelay is zero while still and shorter while reduced, read when called', (tester) async {
    DeviceProfile.i.override(tier: DeviceTier.high);
    expect(stagger.motionDelay(MotionClass.essential), stagger);
    DeviceProfile.i.override(tier: DeviceTier.low);
    expect(stagger.motionDelay(MotionClass.essential), stagger * 0.5);
    expect(stagger.motionDelay(MotionClass.decorative), Duration.zero);
    expect(stagger.motionDelay(MotionClass.ambient), Duration.zero);
  });

  testWidgets('play(delay:) holds its start, without repainting, then runs to the end', (tester) async {
    DeviceProfile.i.override(tier: DeviceTier.high);
    final card = MotionController(kind: MotionClass.essential, vsync: tester, duration: run, watch: false);
    final statuses = <AnimationStatus>[];
    var ticks = 0;
    card
      ..addListener(() => ticks++)
      ..addStatusListener(statuses.add);
    var done = false;
    unawaited(card.play(delay: stagger).then((_) => done = true));
    await tester.pump();
    await tester.pump(stagger - const Duration(milliseconds: 20));
    expect(card.value, 0);
    expect(ticks, 0);
    await tester.pump(const Duration(milliseconds: 120));
    expect(card.value, greaterThan(0));
    await tester.pump(run);
    expect(card.value, 1);
    expect(done, isTrue);
    expect(statuses, [AnimationStatus.forward, AnimationStatus.completed]);
    card.dispose();
  });

  testWidgets('a reduced delay is shorter and a still one is skipped', (tester) async {
    DeviceProfile.i.override(tier: DeviceTier.low);
    final card = MotionController(kind: MotionClass.essential, vsync: tester, duration: run, watch: false);
    unawaited(card.play(delay: stagger));
    await tester.pump();
    await tester.pump(stagger * 0.5 + const Duration(milliseconds: 20));
    expect(card.value, greaterThan(0));
    card.dispose();
    final glow = MotionController(kind: MotionClass.decorative, vsync: tester, duration: run, value: 0, watch: false);
    unawaited(glow.play(delay: stagger));
    expect(glow.value, 1);
    expect(glow.isAnimating, isFalse);
    glow.dispose();
  });

  testWidgets('loop(delay:) starts after the delay and halt cancels it', (tester) async {
    DeviceProfile.i.override(tier: DeviceTier.high);
    final dot = MotionController(kind: MotionClass.feedback, vsync: tester, duration: run, watch: false);
    unawaited(dot.loop(delay: stagger));
    expect(dot.isAnimating, isFalse);
    await tester.pump(stagger);
    expect(dot.isAnimating, isTrue);
    dot.halt();
    final late = MotionController(kind: MotionClass.feedback, vsync: tester, duration: run, watch: false);
    unawaited(late.loop(delay: stagger));
    late.halt();
    await tester.pump(stagger * 2);
    expect(late.isAnimating, isFalse);
    dot.dispose();
    late.dispose();
  });
}
