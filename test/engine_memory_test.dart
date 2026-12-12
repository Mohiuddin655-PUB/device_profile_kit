import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'engine_fakes.dart';
import 'support/kit_harness.dart';

void main() {
  testWidgets('every memory warning reaches the app, also past maxMemoryDrops', (tester) async {
    final channel = FakeChannel([highSpecs]);
    final delegate = RecordingDelegate();
    final states = <DeviceProfileState>[];
    var heard = 0;
    final engine = engineOn(channel, delegate, states, onMemoryPressure: () => heard++);
    addTearDown(engine.dispose);
    await engine.start();
    for (var n = 0; n < 3; n++) {
      channel.signal(DeviceProfileKeys.memoryPressure);
    }
    await tester.pump();
    expect((delegate.pressure, heard), (3, 3));
    expect(states.last.live.memoryDrops, 1);
  });

  testWidgets('DeviceProfile.i.memoryPressure sends an event per warning', (tester) async {
    await startKit();
    addTearDown(stopKit);
    MockStreamHandlerEventSink? events;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockStreamHandler(
      const EventChannel(DeviceProfileKeys.signalsChannel),
      MockStreamHandler.inline(
        onListen: (_, sink) {
          events = sink;
        },
      ),
    );
    // Start again so the engine listens to the handler that can send.
    DeviceProfile.i.dispose();
    await DeviceProfile.i.init();
    var count = 0;
    final subscription = DeviceProfile.i.memoryPressure.listen((_) => count++);
    addTearDown(subscription.cancel);
    for (var n = 0; n < 2; n++) {
      events!.success({DeviceProfileKeys.signalType: DeviceProfileKeys.memoryPressure});
    }
    await tester.pump();
    expect(count, 2);
    // Stops the memory drop's recovery timer before the test ends.
    DeviceProfile.i.dispose();
  });
}
