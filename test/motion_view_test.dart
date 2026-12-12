import 'dart:async';

import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:flutter/animation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/kit_harness.dart';

const Duration run = Duration(milliseconds: 480);

// Runs [controller] once and counts what [view]'s listeners hear.
Future<(int, List<double>, List<AnimationStatus>)> runThrough(WidgetTester tester, AnimationController controller, Animation<double> view) async {
  final values = <double>[];
  final statuses = <AnimationStatus>[];
  void onTick() => values.add(view.value);
  view
    ..addListener(onTick)
    ..addStatusListener(statuses.add);
  unawaited(controller.forward(from: 0));
  var frames = 0;
  while (controller.isAnimating) {
    await tester.pump(const Duration(milliseconds: 8));
    frames++;
  }
  view
    ..removeListener(onTick)
    ..removeStatusListener(statuses.add);
  return (frames, values, statuses);
}

void main() {
  setUp(startKit);
  tearDown(stopKit);

  testWidgets('an attachment view repaints at the reduced rate while reduced, ending on the last frame', (tester) async {
    // Mid tier: heavy motion is reduced.
    final controller = AnimationController(vsync: tester, duration: run);
    final attachment = controller.attachMotion(MotionClass.heavy, watch: false);
    expect(attachment.mode, MotionMode.reduced);
    final (frames, values, statuses) = await runThrough(tester, controller, attachment.view);
    expect(values.length, lessThan(frames * 0.5));
    expect(values.length, greaterThan(frames * 0.15));
    expect(values.last, 1);
    expect(statuses, contains(AnimationStatus.completed));
    attachment.detach();
    controller.dispose();
  });

  testWidgets('a view lets every frame through while full', (tester) async {
    DeviceProfile.i.override(tier: DeviceTier.high);
    final controller = AnimationController(vsync: tester, duration: run);
    final (frames, values, _) = await runThrough(tester, controller, controller.motionView(MotionClass.heavy));
    expect(values.length, greaterThanOrEqualTo(frames));
    controller.dispose();
  });

  testWidgets('motionView follows the profile as it changes', (tester) async {
    final controller = AnimationController(vsync: tester, duration: run);
    final view = controller.motionView(MotionClass.ambient);
    final (frames, values, _) = await runThrough(tester, controller, view);
    expect(values.length, lessThan(frames * 0.5));
    DeviceProfile.i.override(tier: DeviceTier.high);
    final (fullFrames, fullValues, _) = await runThrough(tester, controller, view);
    expect(fullValues.length, greaterThanOrEqualTo(fullFrames));
    controller.dispose();
  });
}
