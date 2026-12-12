import 'package:flutter/animation.dart';

import 'device_profile.dart';
import 'motion_rules.dart';
import 'motion_watchdog.dart';

/// Lets an existing [AnimationController] follow `DeviceProfile.i` for a [MotionClass], without
/// turning it into a `MotionController`: its duration is sized for the mode, it rests on [stillValue] while
/// still, and [onResume] starts it again when the mode allows (a controller can't tell a `repeat` from a
/// `forward`, so the app says how). Call [detach] before disposing the controller.
///
/// A forgotten [detach] doesn't leak: the profile and the watchdog only hold it weakly, and once its controller
/// is disposed it lets go at the next profile change (asserting in debug builds, as that is a bug).
class MotionAttachment implements MotionWatchTarget {
  MotionAttachment._(this.controller, this.kind, this.onResume, this._stillValue, String? label, bool watch)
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

  @override
  final String watchLabel;

  final double? _stillValue;
  final Duration? _duration;
  final Duration? _reverseDuration;
  late final _Link _link;
  MotionMode _cap = MotionMode.full;
  MotionMode? _mode;
  bool _wasRunning = false;
  bool _detached = false;

  /// The value it rests on while still; the controller's end by default.
  double get stillValue => _stillValue ?? controller.upperBound;

  /// How the animation runs right now.
  MotionMode get mode => _mode ?? MotionMode.full;

  /// Whether [detach] ran, by hand or because the controller was found disposed.
  bool get isDetached => _detached;

  @override
  bool get isAnimating => controller.isAnimating;

  @override
  void capMotion(MotionMode cap) {
    _cap = cap;
    _apply();
  }

  // AnimationController has no public disposed flag; its description is the only safe way to ask.
  bool get _controllerDisposed => controller.toStringDetails().contains('; DISPOSED');

  void _apply() {
    if (_detached) return;
    if (_controllerDisposed) {
      detach();
      assert(false, 'MotionAttachment "$watchLabel": its AnimationController was disposed without detach(). Call detach() first.');
      return;
    }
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
  // A disposed controller clears its listeners, so this never runs on one.
  void _holdStill() {
    MotionWatchdog.i.markRunning(_link, running: controller.isAnimating);
    if (_mode != MotionMode.still || !controller.isAnimating) return;
    _wasRunning = true;
    _rest();
  }

  // A run that completes or is dismissed ends here; a bare stop() is caught when frame timings arrive.
  void _onStatus(AnimationStatus status) {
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
    if (_controllerDisposed) return;
    controller
      ..removeListener(_holdStill)
      ..removeStatusListener(_onStatus)
      ..duration = _duration
      ..reverseDuration = _reverseDuration;
  }
}

// What the profile and the watchdog hold instead of the attachment, so they never keep it, or its controller, alive.
class _Link implements MotionWatchTarget {
  _Link(MotionAttachment attachment) : _attachment = WeakReference(attachment), kind = attachment.kind, watchLabel = attachment.watchLabel;

  final WeakReference<MotionAttachment> _attachment;

  @override
  final MotionClass kind;

  @override
  final String watchLabel;

  @override
  bool get isAnimating => _attachment.target?.isAnimating ?? false;

  @override
  void capMotion(MotionMode cap) => _attachment.target?.capMotion(cap);

  void onProfile() {
    final attachment = _attachment.target;
    attachment == null ? cut() : attachment._apply();
  }

  void cut() {
    DeviceProfile.i.removeListener(onProfile);
    MotionWatchdog.i.unwatch(this);
  }
}

/// Attaches an existing controller to the device profile.
extension MotionAttach on AnimationController {
  /// Follows `DeviceProfile.i` for [kind]; see [MotionAttachment]. Watched by the watchdog unless [watch] is false.
  MotionAttachment attachMotion(MotionClass kind, {VoidCallback? onResume, double? stillValue, String? label, bool watch = true}) =>
      MotionAttachment._(this, kind, onResume, stillValue, label, watch);
}
