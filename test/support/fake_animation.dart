import 'dart:ui';

import 'package:device_profile_kit/device_profile_kit.dart';

import 'kit_harness.dart';

const Duration fast = Duration(milliseconds: 4);
const Duration slow = Duration(milliseconds: 40);

/// A watched animation that only records the caps it is given.
class FakeAnimation implements MotionWatchTarget {
  FakeAnimation(this.watchLabel, {this.kind = MotionClass.heavy});

  @override
  final String watchLabel;

  @override
  final MotionClass kind;

  @override
  bool isAnimating = true;

  final List<MotionMode> caps = [];

  @override
  void capMotion(MotionMode cap) => caps.add(cap);
}

/// [count] frames, the first [slowShare] of them slow.
List<FrameTiming> frames(int count, {double slowShare = 0}) => [for (var n = 0; n < count; n++) frame(n < count * slowShare ? slow : fast)];
