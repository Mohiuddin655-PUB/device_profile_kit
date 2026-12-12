import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';

import 'device_profile.dart';
import 'motion_rules.dart';
import 'motion_view.dart';
import 'motion_watchdog.dart';

// Its view is part of its API, so it comes with it.
export 'motion_view.dart';

part 'motion_attachment_link.dart';

// The marker AnimationController's description carries once it is disposed.
const String _disposedMarker = '; DISPOSED';

/// Lets an existing [AnimationController] follow `DeviceProfile.i` for a [MotionClass], without
/// turning it into a `MotionController`: its duration is sized for the mode, it rests on [stillValue] while
/// still, and [onResume] starts it again when the mode allows (a controller can't tell a `repeat` from a
/// `forward`, so the app says how). Call [detach] before disposing the controller.
///
/// A plain controller can't cap its own repaints; hand [view] instead of the controller to a Lottie-like widget so
/// it repaints at most [MotionRules.reducedFps] times a second while reduced.
///
/// A forgotten [detach] doesn't leak: the profile and the watchdog only hold it weakly, and once its controller
/// is disposed it lets go at the next profile change (asserting in debug builds, as that is a bug).
class MotionAttachment implements MotionWatchTarget {
  MotionAttachment._(this.controller, this.kind, this.onResume, this._stillValue, String? label, bool watch, this.repeats)
    : _duration = controller.duration,
      _reverseDuration = controller.reverseDuration,
      watchLabel = label ?? controller.debugLabel ?? kind.name {
    _link = _Link(this);
    _finalizer.attach(this, _link, detach: _link);
    DeviceProfile.i.addListener(_link.onProfile);
    controller
      ..addListener(_holdStill)
      ..addStatusListener(_onStatus);
    if (watch) MotionWatchdog.i.watch(_link);
    _apply();
  }

  // Drops the profile listener and the watch when an attachment is collected without a detach.
  static final Finalizer<_Link> _finalizer = Finalizer((link) => link.cut());

  /// The controller it drives.
  final AnimationController controller;

  /// What the animation is for.
  @override
  final MotionClass kind;

  /// Starts the controller again once it may move, such as `() => controller.repeat()`.
  final VoidCallback? onResume;

  /// Whether the controller runs with `repeat`; a reduced loop keeps its period and repaints less often instead.
  final bool repeats;

  @override
  final String watchLabel;

  final double? _stillValue;
  final Duration? _duration;
  final Duration? _reverseDuration;
  late final _Link _link;

  /// The controller as an animation that repaints at most [MotionRules.reducedFps] times a second while reduced.
  late final MotionView view = MotionView(controller, () => MotionRules.capsFrames(kind, mode, loops: repeats));
  final ValueNotifier<MotionMode> _modeNote = ValueNotifier(MotionMode.full);
  MotionMode _cap = MotionMode.full;
  MotionMode? _mode;
  bool _wasRunning = false;
  bool _detached = false;

  /// The value it rests on while still; the controller's end by default.
  double get stillValue => _stillValue ?? controller.upperBound;

  /// How the animation runs right now: the device's mode for [kind], lowered by the watchdog.
  MotionMode get mode => _mode ?? MotionMode.full;

  /// [mode] to listen to, so a widget hears when the watchdog cuts this animation, not only device changes.
  ValueListenable<MotionMode> get modeListenable => _modeNote;

  /// Whether [detach] ran, by hand or because the controller was found disposed.
  bool get isDetached => _detached;

  @override
  bool get isAnimating => controller.isAnimating;

  @override
  void capMotion(MotionMode cap) {
    _cap = cap;
    _apply();
  }

  // AnimationController has no public disposed flag; its description is the only safe way to ask. Debug builds end
  // it with the debug label, which may hold any text, so only what comes before the label is read.
  bool get _controllerDisposed {
    var details = controller.toStringDetails();
    final label = controller.debugLabel;
    final suffix = '; for $label';
    if (label != null && details.endsWith(suffix)) details = details.substring(0, details.length - suffix.length);
    return details.endsWith(_disposedMarker);
  }

  void _apply() {
    if (_detached) return;
    if (_controllerDisposed) {
      detach();
      assert(false, 'MotionAttachment "$watchLabel": its AnimationController was disposed without detach(). Call detach() first.');
      return;
    }
    final mode = DeviceProfile.i.motionFor(kind).atMost(_cap);
    if (mode == _mode) return;
    final before = _mode;
    _mode = _modeNote.value = mode;
    // Never zero, even while still: a repeat on a zero duration asserts, and throws in release builds.
    final rules = DeviceProfile.i.motionRules;
    final duration = _duration;
    if (duration != null) controller.duration = rules.controllerDurationForMode(kind, mode, duration, loops: repeats);
    final reverse = _reverseDuration;
    if (reverse != null) controller.reverseDuration = rules.controllerDurationForMode(kind, mode, reverse, loops: repeats);
    if (mode == MotionMode.still) {
      _wasRunning = _wasRunning || controller.isAnimating;
      _rest();
    } else if (before == MotionMode.still && _wasRunning) {
      _wasRunning = false;
      onResume?.call();
    }
  }

  // The app may call forward or repeat while still; it settles at once on the still frame.
  // A disposed controller clears its listeners, so this never runs on one.
  void _holdStill() {
    MotionWatchdog.i.markRunning(_link, running: controller.isAnimating);
    if (_mode != MotionMode.still || !controller.isAnimating) return;
    _wasRunning = true;
    _rest();
  }

  // A run that completes or is dismissed ends here; a bare stop() is caught when frame timings arrive. A forward or
  // repeat started while still settles here before its first frame.
  void _onStatus(AnimationStatus status) {
    if (_mode == MotionMode.still && controller.isAnimating) {
      _wasRunning = true;
      _rest();
    }
    if (!status.isAnimating) MotionWatchdog.i.markRunning(_link, running: false);
  }

  void _rest() {
    controller.stop();
    if (controller.value != stillValue) controller.value = stillValue;
  }

  /// Stops following the profile and puts the controller's own durations back. Safe to call more than once,
  /// and after the controller was disposed.
  void detach() {
    if (_detached) return;
    _detached = true;
    _finalizer.detach(_link);
    _link.cut();
    _modeNote.dispose();
    if (_controllerDisposed) return;
    controller
      ..removeListener(_holdStill)
      ..removeStatusListener(_onStatus)
      ..duration = _duration
      ..reverseDuration = _reverseDuration;
  }
}
