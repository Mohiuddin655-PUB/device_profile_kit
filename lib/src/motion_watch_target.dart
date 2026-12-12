import 'motion_rules.dart';

// Doc references only.
import 'motion_watchdog.dart' show MotionWatchdog;

/// One animation the [MotionWatchdog] can judge and cut back.
abstract interface class MotionWatchTarget {
  /// A name for reports, such as the controller's debug label.
  String get watchLabel;

  /// What the animation is for.
  MotionClass get kind;

  /// Whether it is moving right now.
  bool get isAnimating;

  /// The most motion it may use now; [MotionMode.full] lifts the cap.
  void capMotion(MotionMode cap);
}
