import 'package:flutter/widgets.dart';

import 'budget/device_budget.dart';
import 'budget/device_load.dart';
import 'device_profile.dart';
import 'motion_rules.dart';
import 'motion_watchdog.dart';

enum _Intent { none, play, loop }

/// An [AnimationController] that follows `DeviceProfile.i` for its [kind].
///
/// Start it with [play] or [loop] instead of `forward` or `repeat`: while its mode is still it rests on [stillValue],
/// and it starts or stops by itself when the mode changes (a hot phone, battery saver, dropped frames).
/// A reduced essential or feedback animation runs shorter; a reduced ambient or heavy one repaints at most
/// [MotionRules.reducedFps] times a second. When [watch] is on, the [MotionWatchdog] cuts back this one animation
/// by itself if frames turn slow while it runs, and lets it try again later.
class MotionController extends AnimationController implements MotionWatchTarget {
  /// Creates a controller for an animation of [kind].
  MotionController({
    required this.kind,
    required super.vsync,
    required Duration duration,
    Duration? reverseDuration,
    this._stillValue,
    super.value,
    super.lowerBound,
    super.upperBound,
    super.debugLabel,
    bool watch = true,
    this.budget,
    this.budgetLoad,
  }) : _duration = duration,
       _reverseDuration = reverseDuration,
       _mode = DeviceProfile.i.motionFor(kind),
       super(duration: DeviceProfile.i.motionDurationFor(kind, duration)) {
    if (reverseDuration != null) this.reverseDuration = DeviceProfile.i.motionDurationFor(kind, reverseDuration);
    DeviceProfile.i.addListener(_onProfile);
    if (watch) MotionWatchdog.i.watch(this);
    // A one-off run gives its budget room back as soon as it ends.
    if (budget != null) addStatusListener(_onStatus);
  }

  void _onStatus(AnimationStatus status) {
    if (_intent == _Intent.play && !status.isAnimating) _drop();
  }

  /// What the animation is for.
  @override
  final MotionClass kind;

  /// Its feature name in the [DeviceBudget]; it holds that room only while it runs. Null takes no part.
  final String? budget;

  /// Its load, when [budget] isn't in the preset.
  final DeviceLoad? budgetLoad;

  final Duration _duration;
  final Duration? _reverseDuration;
  final double? _stillValue;
  MotionMode _mode;
  MotionMode _cap = MotionMode.full;
  DeviceBudgetSlot? _slot;
  _Intent _intent = _Intent.none;
  bool _loopReverse = false;
  final Stopwatch _clock = Stopwatch()..start();
  int _lastPaintUs = -1 << 30;
  bool _marked = false;

  /// How the animation runs right now.
  MotionMode get mode => _mode;

  /// The value it rests on while still; the end by default, so it shows its finished look.
  double get stillValue => _stillValue ?? upperBound;

  /// Runs once to the end, or rests on [stillValue] while still.
  TickerFuture play({double? from}) {
    _intent = _Intent.play;
    _hold();
    if (_mode == MotionMode.still) return _rest();
    return forward(from: from);
  }

  /// Runs in a loop, or rests on [stillValue] while still; picks up again when the mode allows.
  TickerFuture loop({bool reverse = false}) {
    _intent = _Intent.loop;
    _loopReverse = reverse;
    _hold();
    if (_mode == MotionMode.still) return _rest();
    return repeat(reverse: reverse);
  }

  /// Stops, and stays stopped when the mode changes.
  void halt() {
    _intent = _Intent.none;
    stop();
    _drop();
  }

  void _hold() {
    final name = budget;
    if (name == null || _slot != null) return;
    _slot = DeviceBudget.i.acquire(name, load: budgetLoad)..addListener(_onProfile);
    _onProfile();
  }

  void _drop() {
    _slot
      ?..removeListener(_onProfile)
      ..release();
    _slot = null;
  }

  MotionMode get _budgetCap => switch (_slot?.value) {
    DeviceLoadMode.skipped => MotionMode.still,
    DeviceLoadMode.reduced => MotionMode.reduced,
    _ => MotionMode.full,
  };

  TickerFuture _rest() {
    stop();
    value = stillValue;
    return TickerFuture.complete();
  }

  @override
  String get watchLabel => debugLabel ?? kind.name;

  @override
  void capMotion(MotionMode cap) {
    _cap = cap;
    _onProfile();
  }

  void _onProfile() {
    final allowed = DeviceProfile.i.motionFor(kind);
    // The lower of what the device allows and what the watchdog left this animation.
    final capped = allowed.index < _cap.index ? allowed : _cap;
    final mode = capped.index < _budgetCap.index ? capped : _budgetCap;
    if (mode == _mode) return;
    _mode = mode;
    final rules = DeviceProfile.i.motionRules;
    duration = rules.durationForMode(kind, mode, _duration);
    final reverse = _reverseDuration;
    if (reverse != null) reverseDuration = rules.durationForMode(kind, mode, reverse);
    if (_intent == _Intent.none) return;
    if (_mode == MotionMode.still) {
      _rest();
    } else if (_intent == _Intent.loop) {
      // A running loop keeps its old period until restarted.
      repeat(reverse: _loopReverse);
    }
  }

  bool get _capsFrames => _mode == MotionMode.reduced && !MotionRules.shortensWhenReduced(kind);

  // Stops always come through here, ending a run or not, so the watchdog learns the exact moment.
  @override
  void stop({bool canceled = true}) {
    super.stop(canceled: canceled);
    if (!_marked) return;
    _marked = false;
    MotionWatchdog.i.markRunning(this, running: false);
  }

  @override
  void notifyListeners() {
    // The first tick of a run is the earliest moment it is known to move.
    if (!_marked && isAnimating) {
      _marked = true;
      MotionWatchdog.i.markRunning(this, running: true);
    }
    // The last frame of a run always paints, so it never stops short of its end.
    if (_capsFrames && isAnimating) {
      final now = _clock.elapsedMicroseconds;
      // A little slack, so frame jitter doesn't halve the rate again.
      final gap = (900000 / DeviceProfile.i.motionRules.reducedFps).round();
      if (now - _lastPaintUs < gap) return;
      _lastPaintUs = now;
    }
    super.notifyListeners();
  }

  @override
  void dispose() {
    MotionWatchdog.i.unwatch(this);
    _drop();
    DeviceProfile.i.removeListener(_onProfile);
    super.dispose();
  }
}
