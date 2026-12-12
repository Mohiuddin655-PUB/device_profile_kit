import 'dart:ui';

import 'package:device_profile_kit/src/jank_monitor.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/kit_harness.dart';

const Duration _healthy120 = Duration(milliseconds: 12);
const Duration _slow = Duration(milliseconds: 40);
const Duration _fast = Duration(milliseconds: 4);

const JankConfig _config = JankConfig(
  enabled: true,
  warmUp: Duration.zero,
  windowFrames: 10,
  windowsInRow: 1,
  cooldown: Duration.zero,
  maxDrops: 1,
  recoverAfterSmoothWindows: 2,
);

List<FrameTiming> _frames(Duration cost, [int count = 10]) => [for (var n = 0; n < count; n++) frame(cost)];

void main() {
  testWidgets('12 ms frames on a 120 Hz display are not jank by default', (tester) async {
    tester.view.display.refreshRate = 120;
    addTearDown(tester.view.display.resetRefreshRate);
    var drops = 0;
    final monitor = JankMonitor(onJank: () => drops++, config: _config)..start();
    addTearDown(monitor.dispose);
    monitor.addTimingsForTest(_frames(_healthy120));
    expect(drops, 0);
  });

  testWidgets('a lower minSlowFrame makes the same frames slow at 120 Hz', (tester) async {
    tester.view.display.refreshRate = 120;
    addTearDown(tester.view.display.resetRefreshRate);
    var drops = 0;
    const strict = JankConfig(enabled: true, warmUp: Duration.zero, windowFrames: 10, windowsInRow: 1, minSlowFrame: Duration.zero);
    final monitor = JankMonitor(onJank: () => drops++, config: strict)..start();
    addTearDown(monitor.dispose);
    monitor.addTimingsForTest(_frames(_healthy120));
    expect(drops, 1);
  });

  testWidgets('at maxDrops it keeps watching, steps back up, and can drop again', (tester) async {
    var drops = 0;
    var recovers = 0;
    final monitor = JankMonitor(onJank: () => drops++, onRecover: () => recovers++, config: _config)..start();
    addTearDown(monitor.dispose);
    monitor.addTimingsForTest(_frames(_slow));
    expect((drops, monitor.activeDrops), (1, 1));
    // At the cap: more janky windows drop no further.
    monitor.addTimingsForTest(_frames(_slow, 30));
    expect(drops, 1);
    monitor.addTimingsForTest(_frames(_fast, 20));
    expect((recovers, monitor.activeDrops), (1, 0));
    monitor.addTimingsForTest(_frames(_slow));
    expect((drops, monitor.activeDrops), (2, 1));
  });
}
