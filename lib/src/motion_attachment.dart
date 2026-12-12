import 'package:flutter/animation.dart';

import 'device_profile.dart';
import 'motion_rules.dart';
import 'motion_watchdog.dart';

/// Lets an existing [AnimationController] follow `DeviceProfile.i` for a [MotionClass], without
/// turning it into a `MotionController`: its duration is sized for the mode, it rests on [stillValue] while
/// still, and [onResume] starts it again when the mode allows (a controller can't tell a `repeat` from a
/// `forward`, so the app says how). Call [detach] before disposing the controller.
class MotionAttachment implements MotionWatchTarget {
  MotionAttachment._(this.controller, this.kind, this.onResume, this._stillValue, String? label, bool watch)
    : _duration = controller.duration,
      _reverseDuration = controller.reverseDuration,
      watchLabel = label ?? controller.debugLabel ?? kind.name {
    DeviceProfile.i.addListener(_apply);
    controller.addListener(_holdStill);
    if (watch) MotionWatchdog.i.watch(this);
    _apply();
  }

  /// The controller it drives.
  final AnimationController controller;

  /// What the animation is for.
  @override
  final MotionClass kind;

  /// Starts the controller again once it may move, such as `() => controller.repeat()`.
  final VoidCallback? onResume;

  @override
  final String watchLabel;

  final double? _stillValue;
  final Duration? _duration;
  final Duration? _reverseDuration;
  MotionMode _cap = MotionMode.full;
  MotionMode? _mode;
  bool _wasRunning = false;

  /// The value it rests on while still; the controller's end by default.
  double get stillValue => _stillValue ?? controller.upperBound;

  /// How the animation runs right now.
  MotionMode get mode => _mode ?? MotionMode.full;

  @override
  bool get isAnimating => controller.isAnimating;

  @override
  void capMotion(MotionMode cap) {
    _cap = cap;
    _apply();
  }

  void _apply() {
    final allowed = DeviceProfile.i.motionFor(kind);
    final mode = allowed.index < _cap.index ? allowed : _cap;
    if (mode == _mode) return;
    final before = _mode;
    _mode = mode;
    final rules = DeviceProfile.i.motionRules;
    final duration = _duration;
    if (duration != null) controller.duration = rules.durationForMode(kind, mode, duration);
    final reverse = _reverseDuration;
    if (reverse != null) controller.reverseDuration = rules.durationForMode(kind, mode, reverse);
    if (mode == MotionMode.still) {
      _wasRunning = _wasRunning || controller.isAnimating;
      _rest();
    } else if (before == MotionMode.still && _wasRunning) {
      _wasRunning = false;
      onResume?.call();
    }
  }

  // The app may call forward or repeat while still; it settles at once on the still frame.
  void _holdStill() {
    if (_mode != MotionMode.still || !controller.isAnimating) return;
    _wasRunning = true;
    _rest();
  }

  void _rest() {
    controller.stop();
    if (controller.value != stillValue) controller.value = stillValue;
  }

  /// Stops following the profile and puts the controller's own durations back.
  void detach() {
    MotionWatchdog.i.unwatch(this);
    DeviceProfile.i.removeListener(_apply);
    controller
      ..removeListener(_holdStill)
      ..duration = _duration
      ..reverseDuration = _reverseDuration;
  }
}

/// Attaches an existing controller to the device profile.
extension MotionAttach on AnimationController {
  /// Follows `DeviceProfile.i` for [kind]; see [MotionAttachment]. Watched by the watchdog unless [watch] is false.
  MotionAttachment attachMotion(MotionClass kind, {VoidCallback? onResume, double? stillValue, String? label, bool watch = true}) =>
      MotionAttachment._(this, kind, onResume, stillValue, label, watch);
}
