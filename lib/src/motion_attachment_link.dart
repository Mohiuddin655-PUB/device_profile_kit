part of 'motion_attachment.dart';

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
  /// Set [repeats] when the controller runs with `repeat`, so it keeps its period while reduced.
  MotionAttachment attachMotion(MotionClass kind, {VoidCallback? onResume, double? stillValue, String? label, bool watch = true, bool repeats = false}) =>
      MotionAttachment._(this, kind, onResume, stillValue, label, watch, repeats);
}
