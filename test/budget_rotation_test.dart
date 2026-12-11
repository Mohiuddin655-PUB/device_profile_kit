import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/kit_harness.dart';

const Duration turn = Duration(seconds: 8);

DeviceBudgetSlot member(String name, {Duration? rotate = turn}) => DeviceBudget.i.acquire(
  name,
  load: DeviceLoad(share: 1, priority: 50, group: DeviceGroups.video, rotate: rotate),
  latest: false,
);

String playing(List<DeviceBudgetSlot> slots) => [
  for (final slot in slots)
    if (slot.value != DeviceLoadMode.skipped) slot.feature,
].join(',');

void main() {
  setUp(startKit);
  tearDown(stopKit);

  testWidgets('skipped members take turns, the longest waiting first', (tester) async {
    DeviceProfile.i.override(tier: DeviceTier.low);
    final slots = [member('a'), member('b'), member('c')];
    // One video at a time on low; the newest joiner plays first.
    expect(playing(slots), 'c');
    await tester.pump(turn);
    expect(playing(slots), 'a');
    await tester.pump(turn);
    expect(playing(slots), 'b');
    await tester.pump(turn);
    expect(playing(slots), 'c');
    await tester.pump(turn);
    expect(playing(slots), 'a');
    DeviceBudget.i.resetForTest();
  });

  testWidgets('nothing turns before the rotate time', (tester) async {
    DeviceProfile.i.override(tier: DeviceTier.low);
    final slots = [member('a'), member('b')];
    await tester.pump(turn - const Duration(milliseconds: 1));
    expect(playing(slots), 'b');
    await tester.pump(const Duration(milliseconds: 1));
    expect(playing(slots), 'a');
    DeviceBudget.i.resetForTest();
  });

  testWidgets('the picked member keeps playing while the others take turns', (tester) async {
    // Two videos at a time on mid: the picked one and one turn.
    final slots = [member('a'), member('b'), member('c'), member('picked')];
    slots.last.bump();
    final seen = <String>{};
    for (var n = 0; n < 6; n++) {
      expect(slots.last.value, DeviceLoadMode.full);
      expect(playing(slots).split(',').length, 2);
      seen.addAll(playing(slots).split(','));
      await tester.pump(turn);
    }
    expect(seen, {'a', 'b', 'c', 'picked'});
    DeviceBudget.i.resetForTest();
  });

  testWidgets('members without rotate stay skipped and set no timer', (tester) async {
    DeviceProfile.i.override(tier: DeviceTier.low);
    final slots = [member('a', rotate: null), member('b', rotate: null)];
    await tester.pump(turn * 3);
    expect(playing(slots), 'b');
    DeviceBudget.i.resetForTest();
  });

  testWidgets('the rotation stops once no member waits', (tester) async {
    DeviceProfile.i.override(tier: DeviceTier.low);
    final a = member('a');
    final b = member('b');
    b.release();
    expect(a.value, DeviceLoadMode.full);
    // A pending timer here would fail the test at its end.
  });
}
