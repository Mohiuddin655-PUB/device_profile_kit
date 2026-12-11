import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/kit_harness.dart';

Widget gates(List<String> features) => Directionality(
  textDirection: TextDirection.ltr,
  child: Column(
    children: [
      for (final feature in features)
        DeviceBudgetGate(
          key: ValueKey(feature),
          feature: feature,
          reduced: Text('$feature reduced'),
          skipped: Text('$feature skipped'),
          child: Text('$feature full'),
        ),
    ],
  ),
);

void main() {
  setUp(
    () => startKit(
      budget: const DeviceBudgetPreset(loads: {'wallpaper': DeviceLoad(share: 30, priority: 30, reducedShare: 0), 'call': DeviceLoad(share: 50, priority: 80)}),
    ),
  );
  tearDown(stopKit);

  testWidgets('a gate shows its mode on its first frame', (tester) async {
    await tester.pumpWidget(gates(['wallpaper']));
    expect(find.text('wallpaper full'), findsOneWidget);
  });

  testWidgets('a gate added during a build moves its siblings after the frame', (tester) async {
    await tester.pumpWidget(gates(['wallpaper']));
    await tester.pumpWidget(gates(['wallpaper', 'call']));
    // The call took the room while the page built; the wallpaper must not rebuild in the middle of that.
    expect(tester.takeException(), isNull);
    expect(find.text('call full'), findsOneWidget);
    expect(find.text('wallpaper full'), findsOneWidget);
    expect(DeviceBudget.i.report, {'wallpaper': 'skipped', 'call': 'full'});
    await tester.pump();
    expect(find.text('wallpaper skipped'), findsOneWidget);
  });

  testWidgets('a gate that leaves gives its room back', (tester) async {
    await tester.pumpWidget(gates(['wallpaper', 'call']));
    await tester.pump();
    expect(find.text('wallpaper skipped'), findsOneWidget);
    await tester.pumpWidget(gates(['wallpaper']));
    await tester.pump();
    expect(find.text('wallpaper full'), findsOneWidget);
    expect(DeviceBudget.i.report, {'wallpaper': 'full'});
  });

  testWidgets('a gate follows a tier change', (tester) async {
    await tester.pumpWidget(gates(['call']));
    DeviceProfile.i.override(tier: DeviceTier.low);
    await tester.pump();
    expect(find.text('call reduced'), findsOneWidget);
  });
}
