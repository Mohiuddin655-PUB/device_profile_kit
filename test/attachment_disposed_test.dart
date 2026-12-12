import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:flutter/animation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/kit_harness.dart';

const Duration run = Duration(milliseconds: 400);

void main() {
  setUp(startKit);
  tearDown(stopKit);

  // The attachment learns of disposal from this description; a Flutter change here must fail loudly.
  test('a disposed AnimationController says so in its description, before its label', () {
    final controller = AnimationController(vsync: const TestVSync(), duration: run, debugLabel: 'pinned');
    expect(controller.toStringDetails(), isNot(contains('; DISPOSED')));
    controller.dispose();
    expect(controller.toStringDetails(), contains('; DISPOSED; for pinned'));
  });

  testWidgets('a debug label holding the disposed marker does not detach a live controller', (tester) async {
    final controller = AnimationController(vsync: tester, duration: run, debugLabel: 'odd; DISPOSED');
    final attachment = controller.attachMotion(MotionClass.ambient, watch: false);
    DeviceProfile.i.override(tier: DeviceTier.low);
    expect(tester.takeException(), isNull);
    expect(attachment.isDetached, isFalse);
    expect(attachment.mode, MotionMode.still);
    attachment.detach();
    controller.dispose();
  });

  testWidgets('a disposed controller with a debug label is still found', (tester) async {
    final controller = AnimationController(vsync: tester, duration: run, debugLabel: 'labelled');
    final attachment = controller.attachMotion(MotionClass.ambient, watch: false);
    controller.dispose();
    DeviceProfile.i.override(tier: DeviceTier.low);
    expect(tester.takeException(), isA<AssertionError>());
    expect(attachment.isDetached, isTrue);
  });
}
