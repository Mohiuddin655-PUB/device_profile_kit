import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:flutter/animation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/kit_harness.dart';

void main() {
  setUp(startKit);
  tearDown(stopKit);

  testWidgets('a controller disposed without detach is let go, with an assert in debug', (tester) async {
    DeviceProfile.i.override(tier: DeviceTier.high);
    final controller = AnimationController(vsync: const TestVSync(), duration: const Duration(milliseconds: 400));
    final attachment = controller.attachMotion(MotionClass.ambient);
    controller.dispose();
    // The next profile change finds it disposed: no crash on the controller, it detaches and asserts.
    DeviceProfile.i.override(tier: DeviceTier.low, motion: MotionLevel.off);
    final error = tester.takeException();
    expect(error, isA<AssertionError>());
    expect('$error', contains('detach()'));
    expect(attachment.isDetached, isTrue);
    // Let go: later changes no longer reach it.
    DeviceProfile.i.override(tier: DeviceTier.high);
    expect(tester.takeException(), isNull);
    attachment.detach();
  });

  testWidgets('detach after dispose is safe and detach twice is too', (tester) async {
    final controller = AnimationController(vsync: const TestVSync(), duration: const Duration(milliseconds: 400));
    final attachment = controller.attachMotion(MotionClass.ambient);
    controller.dispose();
    attachment
      ..detach()
      ..detach();
    DeviceProfile.i.override(tier: DeviceTier.low);
    expect(tester.takeException(), isNull);
    expect(attachment.isDetached, isTrue);
  });
}
