import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import 'device_profile.dart';
import 'motion_frame_gate.dart';
import 'motion_rules.dart';
import 'motion_watchdog.dart';

/// A [Ticker] that follows `DeviceProfile.i` for its [kind], for motion driven by hand from a tick callback, such
/// as a timeline, a voice wave or a background clock.
///
/// After [start] it stops while still, calls [onTick] at most [MotionRules.reducedFps] times a second while
/// reduced, and runs on every frame while full; it starts again by itself when the mode allows. The elapsed time it
/// passes counts only the time it ran, so it never jumps when it starts again. When [watch] is on, the
/// [MotionWatchdog] cuts it back by itself if frames turn slow while it runs. [dispose] it with its owner.
class MotionTicker implements MotionWatchTarget {
  /// Creates a ticker on [vsync] for motion of [kind]; it doesn't run until [start].
  MotionTicker(TickerProvider vsync, this.kind, this.onTick, {String? label, bool watch = true})
    : watchLabel = label ?? kind.name,
      _mode = ValueNotifier(DeviceProfile.i.motionFor(kind)) {
    _ticker = vsync.createTicker(_tick);
    DeviceProfile.i.addListener(_sync);
    if (watch) MotionWatchdog.i.watch(this);
  }

  /// What the motion is for.
  @override
  final MotionClass kind;

  /// Called on each frame it may move, with the time it has run.
  final TickerCallback onTick;

  @override
  final String watchLabel;

  final ValueNotifier<MotionMode> _mode;
  final MotionFrameGate _gate = MotionFrameGate();
  late final Ticker _ticker;
  MotionMode _cap = MotionMode.full;
  bool _wanted = false;
  Duration _ran = Duration.zero;
  Duration _last = Duration.zero;

  /// How it runs right now: the device's mode for [kind], lowered by the watchdog.
  MotionMode get mode => _mode.value;

  /// [mode] to listen to, so a widget hears when the watchdog cuts it, not only device changes.
  ValueListenable<MotionMode> get modeListenable => _mode;

  /// Whether [start] was called and [stop] wasn't since; it may still be resting while still.
  bool get isStarted => _wanted;

  @override
  bool get isAnimating => _ticker.isTicking;

  /// Starts it, or waits until the mode allows if it is still now.
  void start() {
    if (_wanted) return;
    _wanted = true;
    _ran = Duration.zero;
    _run();
  }

  /// Stops it until the next [start].
  void stop() {
    _wanted = false;
    _pause();
  }

  @override
  void capMotion(MotionMode cap) {
    _cap = cap;
    _sync();
  }

  void _sync() {
    final next = DeviceProfile.i.motionFor(kind).atMost(_cap);
    if (next == mode) return;
    _mode.value = next;
    next == MotionMode.still ? _pause() : _run();
  }

  void _run() {
    if (!_wanted || mode == MotionMode.still || _ticker.isActive) return;
    _gate.reset();
    _ticker.start();
    MotionWatchdog.i.markRunning(this, running: true);
  }

  void _pause() {
    if (!_ticker.isActive) return;
    // Keeps the time run so far, so the next run carries on from it.
    _ran += _last;
    _last = Duration.zero;
    _ticker.stop();
    MotionWatchdog.i.markRunning(this, running: false);
  }

  void _tick(Duration elapsed) {
    _last = elapsed;
    final reduced = mode == MotionMode.reduced;
    final at = _ran + elapsed;
    if (reduced && !_gate.pass(at.inMicroseconds, DeviceProfile.i.motionRules.reducedFps)) return;
    onTick(at);
  }

  /// Stops it for good and lets go of the profile and the watchdog.
  void dispose() {
    _wanted = false;
    _pause();
    MotionWatchdog.i.unwatch(this);
    DeviceProfile.i.removeListener(_sync);
    _ticker.dispose();
    _mode.dispose();
  }
}

/// Creates a [MotionTicker]: a [Ticker] for motion of [kind] that stops while still, ticks less often while reduced
/// and is watched by the [MotionWatchdog]; call `start()` to run it and `dispose()` with its owner.
MotionTicker createMotionTicker(TickerProvider vsync, MotionClass kind, TickerCallback onTick, {String? label, bool watch = true}) =>
    MotionTicker(vsync, kind, onTick, label: label, watch: watch);
