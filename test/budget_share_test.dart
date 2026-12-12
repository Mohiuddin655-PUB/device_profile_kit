import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/kit_harness.dart';

DeviceBudget get budget => DeviceBudget.i;

DeviceBudgetSlot video(String name, double priority, {bool latest = false}) => budget.acquire(
  name,
  load: DeviceLoad(share: 1, priority: priority, group: DeviceGroups.video),
  latest: latest,
);

void main() {
  setUp(
    () => startKit(
      budget: const DeviceBudgetPreset(
        loads: {
          'call': DeviceLoad(share: 50, priority: 80),
          'wallpaper': DeviceLoad(share: 30, priority: 50),
          'confetti': DeviceLoad(share: 20, priority: 10),
          'big': DeviceLoad(share: 90, priority: 100),
        },
      ),
    ),
  );
  tearDown(stopKit);

  test('the lowest priority runs reduced, then is skipped, when the room runs out', () {
    final call = budget.acquire('call');
    final wallpaper = budget.acquire('wallpaper');
    final confetti = budget.acquire('confetti');
    // Mid tier: 70. Call 50 in full, wallpaper reduced to 15, confetti's 10 doesn't fit.
    expect([call.value, wallpaper.value, confetti.value], [DeviceLoadMode.full, DeviceLoadMode.reduced, DeviceLoadMode.skipped]);
    expect(budget.used, 65);
    expect(budget.report, {'call': 'full', 'wallpaper': 'reduced', 'confetti': 'skipped'});
  });

  test('priority 100 always runs in full, even past the capacity', () {
    final call = budget.acquire('call');
    final big = budget.acquire('big');
    expect(big.value, DeviceLoadMode.full);
    expect(call.value, DeviceLoadMode.skipped);
    DeviceProfile.i.override(tier: DeviceTier.low);
    expect(big.value, DeviceLoadMode.full);
  });

  test('releasing frees room and the others come back', () async {
    final call = budget.acquire('call');
    final confetti = budget.acquire('confetti');
    final wallpaper = budget.acquire('wallpaper');
    expect(confetti.value, DeviceLoadMode.skipped);
    var told = 0;
    confetti.addListener(() => told++);
    call.release();
    expect([wallpaper.value, confetti.value], [DeviceLoadMode.full, DeviceLoadMode.full]);
    // Values are current at once; listeners hear of it once, after the change set.
    expect(told, 0);
    await Future<void>.delayed(Duration.zero);
    expect(told, 1);
    expect(budget.report.containsKey('call'), isFalse);
  });

  test('a tier change moves the modes too', () {
    final wallpaper = budget.acquire('wallpaper');
    final confetti = budget.acquire('confetti');
    DeviceProfile.i.override(tier: DeviceTier.low);
    expect([wallpaper.value, confetti.value], [DeviceLoadMode.full, DeviceLoadMode.reduced]);
  });

  test('group limits allow 1, 2 and 4 videos by tier', () {
    for (final (tier, limit) in [(DeviceTier.low, 1), (DeviceTier.mid, 2), (DeviceTier.high, 4)]) {
      DeviceProfile.i.override(tier: tier);
      final slots = [for (var n = 0; n < 6; n++) video('v$n', 50)];
      expect(slots.where((s) => s.value != DeviceLoadMode.skipped).length, limit, reason: tier.name);
      for (final slot in slots) {
        slot.release();
      }
    }
  });

  test('the latest picked member of a group plays first, below priority 100', () {
    final a = video('a', 50);
    final b = video('b', 60);
    final c = video('c', 70);
    expect([a.value, b.value, c.value], [DeviceLoadMode.skipped, DeviceLoadMode.full, DeviceLoadMode.full]);
    a.bump();
    expect([a.value, b.value, c.value], [DeviceLoadMode.full, DeviceLoadMode.skipped, DeviceLoadMode.full]);
    final d = video('d', 10, latest: true);
    expect([a.value, d.value], [DeviceLoadMode.skipped, DeviceLoadMode.full]);
    final call = video('call', 100);
    expect([call.value, d.value, c.value], [DeviceLoadMode.full, DeviceLoadMode.full, DeviceLoadMode.skipped]);
  });

  test('acquire with latest true is picked, with latest false it only joins', () {
    final first = video('first', 90);
    final second = video('second', 80);
    video('joiner', 10);
    expect([first.value, second.value], [DeviceLoadMode.full, DeviceLoadMode.full]);
    final picked = video('picked', 10, latest: true);
    expect([picked.value, first.value, second.value], [DeviceLoadMode.full, DeviceLoadMode.full, DeviceLoadMode.skipped]);
  });

  test('update(priority) ranks the slot again', () {
    DeviceProfile.i.override(tier: DeviceTier.low);
    final a = video('a', 30);
    final b = video('b', 60);
    expect([a.value, b.value], [DeviceLoadMode.skipped, DeviceLoadMode.full]);
    a.update(priority: 90);
    expect([a.value, b.value], [DeviceLoadMode.full, DeviceLoadMode.skipped]);
    a.release();
    expect(b.value, DeviceLoadMode.full);
  });

  test('wouldRun answers without taking room', () {
    budget.acquire('call');
    expect(budget.wouldRun('confetti'), DeviceLoadMode.full);
    expect(budget.wouldRun('wallpaper'), DeviceLoadMode.reduced);
    expect(budget.report, {'call': 'full'});
    budget.acquire('wallpaper');
    expect(budget.wouldRun('confetti'), DeviceLoadMode.skipped);
    expect(budget.wouldRun('big'), DeviceLoadMode.full);
    expect(budget.report, {'call': 'full', 'wallpaper': 'reduced'});
    DeviceProfile.i.override(tier: DeviceTier.low);
    video('v', 50);
    // Acquired, a latest video ranks first and pushes 'v' out, so it would play: wouldRun says the same.
    expect(budget.wouldRun('v2', load: const DeviceLoad(share: 1, priority: 99, group: DeviceGroups.video)), DeviceLoadMode.full);
    expect(budget.wouldRun('v2', load: const DeviceLoad(share: 1, priority: 10, group: DeviceGroups.video), latest: false), DeviceLoadMode.skipped);
  });

  test('a feature in no preset and with no load asserts in debug', () {
    budget.acquire('call');
    expect(() => budget.acquire('free'), throwsAssertionError);
    expect(() => budget.wouldRun('unknown'), throwsAssertionError);
    final inline = budget.acquire('free', load: const DeviceLoad(share: 0, priority: 100));
    expect(inline.value, DeviceLoadMode.full);
    expect(budget.used, 50);
  });
}
