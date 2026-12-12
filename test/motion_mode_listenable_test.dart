import 'dart:async';

import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:flutter/animation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_animation.dart';
import 'support/kit_harness.dart';

const Duration run = Duration(seconds: 1);

void main() {
  setUp(() async {
    await startKit();
    MotionWatchdog.i
      ..config = const MotionWatchdogConfig(enabled: true)
      ..clock = () => 0;
    DeviceProfile.i.override(tier: DeviceTier.high);
  });
  tearDown(stopKit);

  testWidgets('a MotionController tells its listeners when the watchdog cuts it', (tester) async {
    final waves = MotionController(kind: MotionClass.decorative, vsync: tester, duration: run, debugLabel: 'listen_waves');
    final heard = <MotionMode>[];
    waves.modeListenable.addListener(() => heard.add(waves.modeListenable.value));
    unawaited(waves.loop());
    MotionWatchdog.i.addTimingsForTest(frames(60, slowShare: 1));
    expect(heard, [MotionMode.reduced]);
    DeviceProfile.i.override(tier: DeviceTier.low);
    expect(heard, [MotionMode.reduced, MotionMode.still]);
    waves.dispose();
    MotionWatchdog.i.resetForTest();
  });

  testWidgets('a MotionAttachment tells its listeners when the watchdog cuts it', (tester) async {
    final controller = AnimationController(vsync: tester, duration: run);
    final attachment = controller.attachMotion(MotionClass.ambient, label: 'listen_shimmer', repeats: true);
    final heard = <MotionMode>[];
    attachment.modeListenable.addListener(() => heard.add(attachment.modeListenable.value));
    unawaited(controller.repeat());
    MotionWatchdog.i
      ..addTimingsForTest(frames(60, slowShare: 1))
      ..addTimingsForTest(frames(60, slowShare: 1));
    expect(heard, [MotionMode.reduced, MotionMode.still]);
    expect(controller.isAnimating, isFalse);
    attachment.detach();
    controller.dispose();
    MotionWatchdog.i.resetForTest();
  });
}
