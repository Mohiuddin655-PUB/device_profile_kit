import 'dart:ui';

import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_animation.dart';
import 'support/kit_harness.dart';

const Duration minute = Duration(minutes: 1);

MotionWatchdog get dog => MotionWatchdog.i;

int _now = 0;

List<FrameTiming> framesFrom(int from, int count, {double slowShare = 0}) => [
  for (var n = 0; n < count; n++) frameAt(from + n * 20000, n < count * slowShare ? slow : fast),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    _now = 0;
    dog
      ..config = const MotionWatchdogConfig(enabled: true, recoverAfter: minute)
      ..clock = () => _now;
  });
  tearDown(dog.resetForTest);

  test('identical tiles under one label are cut together', () {
    final tiles = [for (var n = 0; n < 3; n++) FakeAnimation('feed_tile')];
    for (final tile in tiles) {
      dog.watch(tile);
    }
    dog.addTimingsForTest(framesFrom(0, 60, slowShare: 1));
    for (final tile in tiles) {
      expect(tile.caps, [MotionMode.reduced]);
    }
    expect(dog.report, {'feed_tile': 'reduced'});
  });

  testWidgets('a label keeps its cut after its last animation goes, and a new one starts at it', (tester) async {
    final first = FakeAnimation('reward_confetti');
    dog
      ..watch(first)
      ..addTimingsForTest(framesFrom(0, 60, slowShare: 1))
      ..unwatch(first);
    expect(dog.report, isEmpty, reason: 'the report lists only what is watched');
    // Closed screens don't earn their way back.
    await tester.pump(minute * 2);
    final reopened = FakeAnimation('reward_confetti');
    dog.watch(reopened);
    expect(reopened.caps, [MotionMode.reduced]);
    // Its wait starts over once it is back.
    await tester.pump(minute);
    expect(reopened.caps, [MotionMode.reduced, MotionMode.full]);
    dog.unwatch(reopened);
  });

  test('animations without a label are judged one by one', () {
    final busy = FakeAnimation(MotionClass.heavy.name);
    final idle = FakeAnimation(MotionClass.heavy.name)..isAnimating = false;
    dog
      ..watch(busy)
      ..watch(idle)
      ..addTimingsForTest(framesFrom(0, 60, slowShare: 1));
    expect(busy.caps, [MotionMode.reduced]);
    expect(idle.caps, isEmpty);
  });

  test('in a crowd that always runs together only the one started last is cut', () {
    final crowd = <FakeAnimation>[];
    for (var n = 0; n < 30; n++) {
      _now = n;
      final tile = FakeAnimation('tile_$n');
      crowd.add(tile);
      dog.watch(tile);
    }
    dog.addTimingsForTest(framesFrom(100, 60, slowShare: 1));
    expect(crowd.last.caps, [MotionMode.reduced]);
    expect([for (final tile in crowd.take(29)) tile.caps], everyElement(isEmpty));
  });
}
