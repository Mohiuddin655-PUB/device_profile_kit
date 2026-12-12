import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:device_profile_kit/src/signal_demand.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'engine_fakes.dart';

/// A channel whose first [failures] group sends fail.
class FlakyChannel extends FakeChannel {
  FlakyChannel(this.failures) : super([]);

  int failures;
  final List<Set<DeviceSignalGroup>> sends = [];

  @override
  Future<void> watchGroups(Set<DeviceSignalGroup> groups) async {
    sends.add(groups);
    if (failures-- > 0) throw PlatformException(code: 'busy');
  }
}

// Away and back one step at a time, as a phone moves through the states.
void resume(WidgetTester tester) {
  for (final state in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
}

void main() {
  tearDown(SignalDemand.i.detach);

  testWidgets('a failed send is tried again after 2, 10 and 30 s, then on resume', (tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final channel = FlakyChannel(4);
    final errors = <String>[];
    SignalDemand.i.attach(channel, (code, _, _) => errors.add(code));
    await tester.pump();
    expect(channel.sends, hasLength(1));
    for (final (wait, sent) in [(2, 2), (10, 3), (30, 4)]) {
      await tester.pump(Duration(seconds: wait) - const Duration(milliseconds: 1));
      expect(channel.sends, hasLength(sent - 1), reason: 'not before $wait s');
      await tester.pump(const Duration(milliseconds: 1));
      expect(channel.sends, hasLength(sent));
    }
    // The tries are used up: only a resume sends again.
    await tester.pump(const Duration(minutes: 5));
    expect(channel.sends, hasLength(4));
    expect(errors, List.filled(4, DeviceProfileErrors.watchFailed));
    resume(tester);
    await tester.pump();
    expect(channel.sends, hasLength(5));
    // Sent now, so a later resume has nothing to send.
    resume(tester);
    await tester.pump();
    expect(channel.sends, hasLength(5));
  });

  testWidgets('a group asked for after a failure goes out with the retry', (tester) async {
    final channel = FlakyChannel(1);
    SignalDemand.i.attach(channel, (_, _, _) {});
    await tester.pump();
    SignalDemand.i.watch({DeviceSignalGroup.accessibility});
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(channel.sends.last, contains(DeviceSignalGroup.accessibility));
    SignalDemand.i.unwatch({DeviceSignalGroup.accessibility});
  });

  testWidgets('a missing native side is not tried again', (tester) async {
    final channel = _Missing();
    SignalDemand.i.attach(channel, (_, _, _) {});
    await tester.pump();
    await tester.pump(const Duration(minutes: 1));
    expect(channel.calls, 1);
  });
}

class _Missing extends FakeChannel {
  _Missing() : super([]);

  int calls = 0;

  @override
  Future<void> watchGroups(Set<DeviceSignalGroup> groups) async {
    calls++;
    throw MissingPluginException();
  }
}
