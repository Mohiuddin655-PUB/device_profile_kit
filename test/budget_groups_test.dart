import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/kit_harness.dart';

DeviceBudget get budget => DeviceBudget.i;

DeviceBudgetSlot start(String name, DeviceLoad load, {bool latest = false}) => budget.acquire(name, load: load, latest: latest);

const DeviceLoad video = DeviceLoad(share: 1, priority: 50, group: DeviceGroups.video);
const DeviceLoad sound = DeviceLoad(share: 1, priority: 50, group: DeviceGroups.audio);
const DeviceLoad clip = DeviceLoad(share: 1, priority: 50, groups: {DeviceGroups.video, DeviceGroups.audio});

void main() {
  setUp(startKit);
  tearDown(stopKit);

  test('wouldRun gives the answer acquire would: a latest video pushes another out and plays', () {
    DeviceProfile.i.override(tier: DeviceTier.low);
    start('a', video.copyWith(priority: 90));
    final asked = budget.wouldRun('b', load: video.copyWith(priority: 10));
    final b = start('b', video.copyWith(priority: 10), latest: true);
    expect([asked, b.value], [DeviceLoadMode.full, DeviceLoadMode.full]);
    b.release();
    expect(budget.wouldRun('b', load: video.copyWith(priority: 10), latest: false), DeviceLoadMode.skipped);
    expect(budget.report, {'a': 'full'});
  });

  test('a load in two groups counts against both limits', () {
    // Low tier: 1 video and 2 sounds at once.
    DeviceProfile.i.override(tier: DeviceTier.low);
    final first = start('clip', clip.copyWith(priority: 90));
    final voice = start('voice', sound.copyWith(priority: 80));
    expect([first.value, voice.value], [DeviceLoadMode.full, DeviceLoadMode.full]);
    // The audio group is full through the clip and the voice note, so another sound waits.
    expect(start('ping', sound.copyWith(priority: 10)).value, DeviceLoadMode.skipped);
    // And the video group is full through the clip alone.
    expect(start('wall', video.copyWith(priority: 10)).value, DeviceLoadMode.skipped);
    expect(budget.wouldRun('clip2', load: clip.copyWith(priority: 10), latest: false), DeviceLoadMode.skipped);
    first.release();
    expect(budget.report, {'voice': 'full', 'ping': 'full', 'wall': 'full'});
  });

  test('the latest of either group plays first', () {
    DeviceProfile.i.override(tier: DeviceTier.low);
    final wall = start('wall', video.copyWith(priority: 90));
    final picked = start('clip', clip.copyWith(priority: 10), latest: true);
    expect([picked.value, wall.value], [DeviceLoadMode.full, DeviceLoadMode.skipped]);
  });

  test('group: and groups: may be given together, and loads compare by value', () {
    const both = DeviceLoad(share: 1, priority: 50, group: DeviceGroups.video, groups: {DeviceGroups.audio});
    expect(both.allGroups, {DeviceGroups.video, DeviceGroups.audio});
    expect(video.allGroups, {DeviceGroups.video});
    expect(const DeviceLoad(share: 1, priority: 50).allGroups, isEmpty);
    // ignore: prefer_const_constructors
    final built = DeviceLoad(share: 1, priority: 50, groups: {DeviceGroups.audio, DeviceGroups.video});
    expect(built, clip);
    expect(built.hashCode, clip.hashCode);
    expect(clip == sound, isFalse);
    expect(clip.copyWith(priority: 60).groups, clip.groups);
  });

  testWidgets('rotation turns pass within each group of a load', (tester) async {
    DeviceProfile.i.override(tier: DeviceTier.low);
    const every = Duration(seconds: 8);
    const turn = DeviceLoad(share: 1, priority: 50, groups: {DeviceGroups.video, DeviceGroups.audio}, rotate: every);
    final a = start('a', turn);
    final b = start('b', turn);
    expect([a.value, b.value], [DeviceLoadMode.skipped, DeviceLoadMode.full]);
    await tester.pump(every);
    expect([a.value, b.value], [DeviceLoadMode.full, DeviceLoadMode.skipped]);
    budget.resetForTest();
  });
}
