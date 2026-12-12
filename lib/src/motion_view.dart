import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';

import 'device_profile.dart';
import 'motion_frame_gate.dart';
import 'motion_rules.dart';

/// [parent] seen through a frame cap: while [capped] says so, its listeners hear at most
/// [MotionRules.reducedFps] ticks a second; otherwise every tick. Hand it to a widget that repaints on every tick
/// of a controller it doesn't own, such as a Lottie or Rive player.
///
/// The last tick of a run, and every status change, always come through, so it never stops short of its end.
class MotionView extends Animation<double> with AnimationLazyListenerMixin, AnimationLocalListenersMixin {
  /// Views [parent], capped while [capped] is true.
  MotionView(this.parent, this.capped);

  /// The animation it shows.
  final Animation<double> parent;

  /// Whether repaints are capped right now; asked on every tick, so it follows the mode as it changes.
  final ValueGetter<bool> capped;

  final MotionFrameGate _gate = MotionFrameGate();
  final Stopwatch _clock = Stopwatch()..start();

  @override
  double get value => parent.value;

  @override
  AnimationStatus get status => parent.status;

  @override
  void addStatusListener(AnimationStatusListener listener) => parent.addStatusListener(listener);

  @override
  void removeStatusListener(AnimationStatusListener listener) => parent.removeStatusListener(listener);

  void _onTick() {
    final parent = this.parent;
    // A controller stops before its last tick, so that tick always passes.
    final moving = parent is AnimationController ? parent.isAnimating : parent.status.isAnimating;
    // A controller's own frame clock where there is one, so the cap holds however frames are scheduled.
    final at = parent is AnimationController ? (parent.lastElapsedDuration ?? Duration.zero).inMicroseconds : _clock.elapsedMicroseconds;
    if (moving && capped() && !_gate.pass(at, DeviceProfile.i.motionRules.reducedFps)) return;
    notifyListeners();
  }

  @override
  void didStartListening() => parent.addListener(_onTick);

  @override
  void didStopListening() => parent.removeListener(_onTick);

  @override
  String toStringDetails() => '${super.toStringDetails()} ${value.toStringAsFixed(3)} of $parent';
}

/// Frame-capped views of any animation, for controllers the app keeps as they are.
extension MotionViewOf on Animation<double> {
  /// This animation, repainting at most [MotionRules.reducedFps] times a second while [kind] is reduced and is a
  /// class that repaints less rather than runs shorter (ambient, heavy, decorative). See [MotionView].
  MotionView motionView(MotionClass kind) => MotionView(this, () => MotionRules.capsFrames(kind, DeviceProfile.i.motionFor(kind)));
}
