import 'dart:async';

import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:flutter/animation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/kit_harness.dart';

const Duration run = Duration(milliseconds: 400);

void main() {
  setUp(startKit);
  tearDown(stopKit);

  testWidgets('a duration follows its class and tier', (tester) async {
    DeviceProfile.i.override(tier: DeviceTier.high);
    expect(run.motion(MotionClass.essential), run);
    DeviceProfile.i.override(tier: DeviceTier.low);
    expect(run.motion(MotionClass.essential), run * 0.5);
    expect(run.motion(MotionClass.decorative), Duration.zero);
    DeviceProfile.i.override(tier: DeviceTier.high, motion: MotionLevel.off);
    expect(run.motion(MotionClass.feedback), Duration.zero);
  });

  test('springy curves are told apart from calm ones', () {
    expect(Curves.elasticOut.isSpringy, isTrue);
    expect(Curves.bounceOut.isSpringy, isTrue);
    expect(Curves.easeOutBack.isSpringy, isTrue);
    expect(Curves.easeOutCubic.isSpringy, isFalse);
    expect(Curves.linear.isSpringy, isFalse);
    expect(Curves.fastOutSlowIn.isSpringy, isFalse);
  });

  testWidgets('a springy curve is calmed only while reduced', (tester) async {
    DeviceProfile.i.override(tier: DeviceTier.high);
    expect(Curves.elasticOut.motion(MotionClass.essential), Curves.elasticOut);
    DeviceProfile.i.override(tier: DeviceTier.low);
    expect(Curves.elasticOut.motion(MotionClass.essential), Curves.easeOutCubic);
    expect(Curves.elasticOut.motion(MotionClass.essential, calm: Curves.easeOut), Curves.easeOut);
    expect(Curves.fastOutSlowIn.motion(MotionClass.essential), Curves.fastOutSlowIn);
  });

  testWidgets('an attached controller rests while still and resumes as told', (tester) async {
    DeviceProfile.i.override(tier: DeviceTier.high);
    final controller = AnimationController(vsync: const TestVSync(), duration: run);
    var resumed = 0;
    final attachment = controller.attachMotion(MotionClass.ambient, onResume: () => resumed++, watch: false);
    unawaited(controller.repeat());
    expect(controller.isAnimating, isTrue);
    DeviceProfile.i.override(tier: DeviceTier.low);
    expect(attachment.mode, MotionMode.still);
    expect(controller.isAnimating, isFalse);
    expect(controller.value, 1);
    unawaited(controller.forward(from: 0));
    expect(controller.isAnimating, isFalse, reason: 'held still even when the app starts it');
    DeviceProfile.i.override(tier: DeviceTier.high);
    expect(resumed, 1);
    attachment.detach();
    controller.dispose();
  });

  testWidgets('an attached controller gets shorter runs while reduced and its own back on detach', (tester) async {
    DeviceProfile.i.override(tier: DeviceTier.low);
    final controller = AnimationController(vsync: const TestVSync(), duration: run, reverseDuration: run * 2);
    final attachment = controller.attachMotion(MotionClass.essential, watch: false);
    expect(controller.duration, run * 0.5);
    expect(controller.reverseDuration, run);
    attachment.detach();
    expect(controller.duration, run);
    expect(controller.reverseDuration, run * 2);
    controller.dispose();
  });
}
