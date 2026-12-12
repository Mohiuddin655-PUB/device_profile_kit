import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'budget/device_budget.dart' show DeviceBudget;
import 'budget/device_load.dart';
import 'device_profile.dart';
import 'motion_delay.dart';
import 'motion_frame_gate.dart';
import 'motion_room.dart';
import 'motion_rules.dart';
import 'motion_watchdog.dart';

// Comes with the controller: its counterpart for motion driven from a tick callback.
export 'motion_ticker.dart';

part 'motion_controller_ticks.dart';

enum _Intent { none, play, loop }

typedef _Repeat = ({double? min, double? max, bool reverse, Duration? period, int? count});

const _Repeat _plainLoop = (min: null, max: null, reverse: false, period: null, count: null);

/// An [AnimationController] that follows `DeviceProfile.i` for its [kind].
///
/// Start it with [play] or [loop] (`repeat` goes the way of [loop]) instead of `forward`: while its mode is still it
/// rests on [stillValue], and it starts or stops by itself when the mode changes (a hot phone, battery saver,
/// dropped frames). A reduced essential or feedback run is shorter; a reduced loop, or a reduced ambient or heavy
/// run, keeps its time and repaints at most [MotionRules.reducedFps] times a second. When [watch] is on, the
/// [MotionWatchdog] cuts back this one animation if frames turn slow while it runs, and lets it try again later.
class MotionController extends AnimationController with _MotionTicks implements MotionWatchTarget {
  /// Creates a controller for an animation of [kind].
  MotionController({
    required this.kind,
    required super.vsync,
    required Duration duration,
    this._reverseDuration,
    this._stillValue,
    super.value,
    super.lowerBound,
    super.upperBound,
    super.debugLabel,
    bool watch = true,
    String? budget,
    DeviceLoad? budgetLoad,
  }) : _duration = duration,
       super(duration: duration) {
    _mode.value = DeviceProfile.i.motionFor(kind);
    _room = MotionRoom(budget, budgetLoad, _sync);
    _size();
    DeviceProfile.i.addListener(_sync);
    addStatusListener(_onStatus);
    if (watch) MotionWatchdog.i.watch(this);
  }

  /// What the animation is for.
  @override
  final MotionClass kind;

  /// Its feature name in the [DeviceBudget]; it holds that room only while it may move. Null takes no part.
  String? get budget => _room.name;

  /// Its load, when [budget] isn't in the preset.
  DeviceLoad? get budgetLoad => _room.load;

  final Duration _duration;
  final Duration? _reverseDuration;
  final double? _stillValue;
  late final MotionRoom _room;
  _Intent _intent = _Intent.none;
  _Repeat _repeat = _plainLoop;
  bool _wantsRoom = false;
  Timer? _wait;

  /// The value it rests on while still; the end by default, so it shows its finished look.
  @override
  double get stillValue => _stillValue ?? upperBound;

  /// Runs once to the end after [delay] (sized like a duration for the mode), or rests on [stillValue] while still.
  TickerFuture play({double? from, Duration? delay}) {
    // Before the intent, so the status this sets can't give back room this run is about to take.
    if (from != null) value = from;
    _start(_Intent.play, _plainLoop);
    if (mode == MotionMode.still) return _rest();
    final wait = DeviceProfile.i.motionRules.durationForMode(kind, mode, delay ?? Duration.zero);
    if (wait <= Duration.zero) return forward();
    final run = duration! * ((upperBound - value).abs() / (upperBound - lowerBound));
    final future = animateWith(DelayedRunSimulation.of(from: value, to: upperBound, delay: wait, run: run));
    // After animateWith, whose stop clears it.
    _delay = wait;
    return future;
  }

  /// Runs in a loop, or rests on [stillValue] while still; picks up again when the mode allows. With [delay] it
  /// first waits on a timer (sized like [play]'s, and only the first time) and the returned future is already
  /// complete, as a loop never ends by itself anyway.
  TickerFuture loop({bool reverse = false, Duration? delay}) {
    final wait = DeviceProfile.i.motionRules.durationForMode(kind, mode, delay ?? Duration.zero);
    if (wait <= Duration.zero) return repeat(reverse: reverse);
    _start(_Intent.loop, (min: null, max: null, reverse: reverse, period: null, count: null));
    if (mode == MotionMode.still) return _rest();
    _wait = Timer(wait, () {
      _wait = null;
      if (mode != MotionMode.still) _repeatNow();
    });
    return TickerFuture.complete();
  }

  /// Goes the way of [loop]: it keeps its period, rests while still and picks up again by itself. With [count] it
  /// is one run, like [play], that ends after [count] turns.
  @override
  TickerFuture repeat({double? min, double? max, bool reverse = false, Duration? period, int? count}) {
    _start(count == null ? _Intent.loop : _Intent.play, (min: min, max: max, reverse: reverse, period: period, count: count));
    if (mode == MotionMode.still) return _rest();
    return _repeatNow();
  }

  /// Stops, and stays stopped when the mode changes.
  void halt() {
    _cancelWait();
    _intent = _Intent.none;
    _wantsRoom = false;
    stop();
    _room.drop();
  }

  void _start(_Intent intent, _Repeat repeat) {
    _cancelWait();
    _intent = intent;
    _repeat = repeat;
    _wantsRoom = true;
    _sync();
    _size();
  }

  TickerFuture _repeatNow() {
    final r = _repeat;
    return super.repeat(min: r.min, max: r.max, reverse: r.reverse, period: r.period ?? _duration, count: r.count);
  }

  void _cancelWait() {
    _wait?.cancel();
    _wait = null;
  }

  void _size() {
    final rules = DeviceProfile.i.motionRules;
    final loops = _intent == _Intent.loop;
    duration = rules.controllerDurationForMode(kind, mode, _duration, loops: loops);
    final reverse = _reverseDuration;
    if (reverse != null) reverseDuration = rules.controllerDurationForMode(kind, mode, reverse, loops: loops);
  }

  // Settles a forward or reverse called by hand while still, and ends a play run's hold on its room.
  void _onStatus(AnimationStatus status) {
    if (mode == MotionMode.still && isAnimating) {
      _rest();
    } else if (_intent == _Intent.play && !status.isAnimating) {
      _wantsRoom = false;
      _room.drop();
    }
  }

  @override
  void _sync() {
    // The device and the watchdog decide whether it may move at all; only then is the budget asked for room.
    final own = DeviceProfile.i.motionFor(kind).atMost(_cap);
    // A play run that goes still is over: it rests and won't start again, so it needs no room.
    if (own == MotionMode.still && _intent == _Intent.play) _wantsRoom = false;
    own != MotionMode.still && _wantsRoom ? _room.hold() : _room.drop();
    final next = own.atMost(_room.cap);
    if (next == mode) return;
    final was = mode;
    _mode.value = next;
    _size();
    if (_intent == _Intent.none) return;
    if (next == MotionMode.still) {
      _cancelWait();
      _rest();
    } else if (_intent == _Intent.loop && _wait == null && (was == MotionMode.still || !isAnimating)) {
      _repeatNow();
    }
  }

  @override
  bool get _capsFrames => MotionRules.capsFrames(kind, mode, loops: _intent == _Intent.loop);

  @override
  void dispose() {
    _cancelWait();
    MotionWatchdog.i.unwatch(this);
    _room.drop();
    DeviceProfile.i.removeListener(_sync);
    super.dispose();
  }
}
