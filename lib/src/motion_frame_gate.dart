/// Lets through at most a given number of frames a second, for motion that is reduced to fewer frames.
class MotionFrameGate {
  static const int _never = -1 << 30;

  int _lastUs = _never;

  /// Whether a frame at [nowUs] microseconds of its run's clock may paint when at most [fps] frames a second do.
  bool pass(int nowUs, int fps) {
    // A little slack, so frame jitter doesn't halve the rate again.
    final gap = (900000 / fps).round();
    // A clock that went back is a new run, whose first frame always paints.
    if (nowUs >= _lastUs && nowUs - _lastUs < gap) return false;
    _lastUs = nowUs;
    return true;
  }

  /// Lets the next frame through, such as when a run starts again on a clock that restarted.
  void reset() => _lastUs = _never;
}
