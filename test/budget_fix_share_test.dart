import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/kit_harness.dart';

DeviceBudget get budget => DeviceBudget.i;

Future<void> settle() => Future<void>.delayed(Duration.zero);

// Counts how often the budget shares out, through the one read every share makes.
class CountingPreset extends DeviceBudgetPreset {
  CountingPreset() : super(loads: const {'call': DeviceLoad(share: 50, priority: 80), 'wallpaper': DeviceLoad(share: 30, priority: 50)});

  int shares = 0;

  @override
  double capacityFor(DeviceProfileState state) {
    shares++;
    return super.capacityFor(state);
  }
}

DeviceBudgetSlot video(String name, double priority, {Duration? rotate}) => budget.acquire(
  name,
  load: DeviceLoad(share: 1, priority: priority, group: DeviceGroups.video, rotate: rotate),
  latest: false,
);

void main() {
  setUp(startKit);
  tearDown(stopKit);

  test('many changes in one go share out once', () async {
    final preset = CountingPreset();
    budget.preset = preset;
    final slots = [for (var n = 0; n < 20; n++) video('v$n', 50)];
    for (var round = 0; round < 10; round++) {
      for (final slot in slots) {
        slot.update(priority: 10 + round * 5.0 + slots.indexOf(slot));
      }
    }
    preset.shares = 0;
    await settle();
    expect(preset.shares, 1);
  });

  test('values, report, used and wouldRun are current right after a change', () {
    budget.preset = CountingPreset();
    final call = budget.acquire('call');
    final wallpaper = budget.acquire('wallpaper');
    expect(budget.report, {'call': 'full', 'wallpaper': 'reduced'});
    expect(budget.used, 65);
    call.release();
    expect(budget.report, {'wallpaper': 'full'});
    expect(wallpaper.value, DeviceLoadMode.full);
    expect(budget.wouldRun('call'), DeviceLoadMode.full);
  });

  test('only listeners whose mode moved are told, once', () async {
    DeviceProfile.i.override(tier: DeviceTier.low);
    final a = video('a', 30);
    final b = video('b', 60);
    final c = video('c', 20);
    expect([a.value, b.value, c.value], [DeviceLoadMode.skipped, DeviceLoadMode.full, DeviceLoadMode.skipped]);
    await settle();
    final told = {'a': 0, 'b': 0, 'c': 0};
    a.addListener(() => told['a'] = told['a']! + 1);
    b.addListener(() => told['b'] = told['b']! + 1);
    c.addListener(() => told['c'] = told['c']! + 1);
    // Up and down and up again in one go: only where it ends counts.
    a.update(priority: 90);
    a.update(priority: 10);
    a.update(priority: 95);
    await settle();
    expect(told, {'a': 1, 'b': 1, 'c': 0});
  });

  test('the budget tells its listeners only when a mode or used moves', () async {
    final call = budget.acquire('call', load: const DeviceLoad(share: 50, priority: 80));
    await settle();
    var told = 0;
    void count() => told++;
    budget.addListener(count);
    addTearDown(() => budget.removeListener(count));
    call.update(priority: 81);
    await settle();
    expect(told, 0);
    call.update(share: 40);
    await settle();
    expect(told, 1);
    budget.acquire('free', load: const DeviceLoad(share: 0, priority: 10));
    await settle();
    expect(told, 2);
  });

  test('DeviceLoad compares by value', () {
    // Built at run time, so not canonicalized as constants would be.
    DeviceLoad make(double share) => DeviceLoad(share: share, priority: 50, group: DeviceGroups.video, rotate: const Duration(seconds: 2));
    expect(make(10), make(10));
    expect(make(10).hashCode, make(10).hashCode);
    expect(make(10), isNot(make(11)));
    expect(make(10), isNot(make(10).copyWith(priority: 51)));
    expect(make(10), isNot(DeviceLoad(share: 10, priority: 50, group: DeviceGroups.audio, rotate: const Duration(seconds: 2))));
    expect(make(10), isNot(DeviceLoad(share: 10, priority: 50, group: DeviceGroups.video)));
    expect(make(10), isNot(make(10).copyWith(reducedShare: 1)));
  });

  testWidgets('a shorter rotate added later turns sooner', (tester) async {
    DeviceProfile.i.override(tier: DeviceTier.low);
    final slow = [video('a', 50, rotate: const Duration(seconds: 8)), video('b', 50, rotate: const Duration(seconds: 8))];
    expect(slow.map((s) => s.value), [DeviceLoadMode.skipped, DeviceLoadMode.full]);
    await tester.pump(const Duration(seconds: 1));
    final quick = video('c', 40, rotate: const Duration(seconds: 1));
    expect(quick.value, DeviceLoadMode.skipped);
    await tester.pump(const Duration(seconds: 1));
    // Before, the 8 second timer already running kept the turn until it fired.
    expect(slow[1].value, DeviceLoadMode.skipped);
    budget.resetForTest();
  });

  testWidgets('a slot taken during layout does not rebuild a sibling in the middle of it', (tester) async {
    budget.preset = CountingPreset();
    Widget page(bool withCall) => Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
        children: [
          const DeviceBudgetGate(feature: 'wallpaper', reduced: Text('wallpaper reduced'), child: Text('wallpaper full')),
          if (withCall)
            LayoutBuilder(
              builder: (context, _) => const DeviceBudgetGate(feature: 'call', child: Text('call full')),
            ),
        ],
      ),
    );
    await tester.pumpWidget(page(false));
    await tester.pumpWidget(page(true));
    expect(tester.takeException(), isNull);
    expect(find.text('call full'), findsOneWidget);
    await tester.pump();
    expect(find.text('wallpaper reduced'), findsOneWidget);
    await tester.pumpWidget(page(false));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('wallpaper full'), findsOneWidget);
  });

  testWidgets('a change between frames reaches the screen in the next frame', (tester) async {
    budget.preset = CountingPreset();
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: DeviceBudgetGate(feature: 'call', reduced: Text('call reduced'), child: Text('call full')),
      ),
    );
    final other = budget.acquire('wallpaper', load: const DeviceLoad(share: 40, priority: 90));
    await tester.pump();
    expect(find.text('call reduced'), findsOneWidget);
    other.release();
    await tester.pump();
    expect(find.text('call full'), findsOneWidget);
  });
}
