import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/kit_harness.dart';

// The test screen is 800 x 600: three columns of 266 px squares, so rows 0 and 1 show in full and a quarter of row 2.
Widget grid() => Directionality(
  textDirection: TextDirection.ltr,
  child: GridView.builder(
    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3),
    itemCount: 30,
    itemBuilder: (context, i) => DeviceBudgetItem(
      feature: 'feed_video',
      builder: (context, mode, pick) => GestureDetector(behavior: HitTestBehavior.opaque, onTap: pick, child: Text('$i ${mode.name}')),
    ),
  ),
);

List<int> playing() => [
  for (var i = 0; i < 30; i++)
    if (find.text('$i full').evaluate().isNotEmpty) i,
];

void main() {
  // Mid tier: two videos at once.
  setUp(
    () => startKit(
      budget: const DeviceBudgetPreset(loads: {'feed_video': DeviceLoad(share: 5, priority: 50, group: DeviceGroups.video)}),
    ),
  );
  tearDown(stopKit);

  testWidgets('the items nearest the middle get the room', (tester) async {
    await tester.pumpWidget(grid());
    await tester.pump();
    // Item 4 sits in the middle, item 1 straight above it.
    expect(playing(), [1, 4]);
    expect(find.text('0 skipped'), findsOneWidget);
  });

  testWidgets('a tapped item plays first, ahead of the best placed ones', (tester) async {
    await tester.pumpWidget(grid());
    await tester.pump();
    // Only the top quarter of item 6 shows, so tap there rather than its centre.
    await tester.tapAt(tester.getTopLeft(find.text('6 skipped')) + const Offset(20, 20));
    await tester.pump();
    expect(playing(), [4, 6]);
  });

  testWidgets('an item scrolled off screen gives its room back', (tester) async {
    await tester.pumpWidget(grid());
    await tester.pump();
    expect(playing(), [1, 4]);
    await tester.drag(find.byType(GridView), const Offset(0, -300));
    await tester.pump();
    await tester.pump();
    // Row 0 has left the screen: item 1's room goes to the items now nearest the middle.
    expect(playing(), [4, 7]);
    expect(DeviceBudget.i.used, 10);
  });
}
