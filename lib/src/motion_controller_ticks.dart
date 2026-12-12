part of 'motion_controller.dart';

// What a MotionController does on each tick and stop, and the mode it shows: it tells the watchdog when it moves,
// stays quiet while a delayed run waits, settles when it moves while still, and caps its repaints while reduced.
mixin _MotionTicks on AnimationController implements MotionWatchTarget {
  final ValueNotifier<MotionMode> _mode = ValueNotifier(MotionMode.full);
  final MotionFrameGate _gate = MotionFrameGate();
  MotionMode _cap = MotionMode.full;
  Duration? _delay;
  bool _marked = false;

  /// How the animation runs right now: the device's mode for its kind, lowered by the watchdog and the budget.
  MotionMode get mode => _mode.value;

  /// [mode] to listen to, so a widget hears when the device, the watchdog or the budget changes it.
  ValueListenable<MotionMode> get modeListenable => _mode;

  /// The value it rests on while still.
  double get stillValue;

  bool get _capsFrames;

  void _sync();

  @override
  String get watchLabel => debugLabel ?? kind.name;

  @override
  void capMotion(MotionMode cap) {
    _cap = cap;
    _sync();
  }

  TickerFuture _rest() {
    stop();
    if (value != stillValue) value = stillValue;
    return TickerFuture.complete();
  }

  // Stops always come through here, ending a run or not, so the watchdog learns the exact moment.
  @override
  void stop({bool canceled = true}) {
    _delay = null;
    super.stop(canceled: canceled);
    if (!_marked) return;
    _marked = false;
    MotionWatchdog.i.markRunning(this, running: false);
  }

  @override
  void notifyListeners() {
    final delay = _delay;
    // Nothing moves while a delayed run waits, so there is nothing to repaint and nothing to judge.
    if (delay != null && (lastElapsedDuration ?? Duration.zero) < delay) return;
    // forward, reverse or animateTo called by hand while still settle on the still frame.
    if (mode == MotionMode.still && isAnimating) {
      _rest();
      return;
    }
    // The first tick of a run is the earliest moment it is known to move.
    if (!_marked && isAnimating) {
      _marked = true;
      MotionWatchdog.i.markRunning(this, running: true);
    }
    // The last frame of a run always paints, so it never stops short of its end.
    // Timed by the run's own clock, the frame clock, so the cap holds however frames are scheduled.
    final at = (lastElapsedDuration ?? Duration.zero).inMicroseconds;
    if (_capsFrames && isAnimating && !_gate.pass(at, DeviceProfile.i.motionRules.reducedFps)) return;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _mode.dispose();
    super.dispose();
  }
}
