import 'dart:math' as math;
import 'dart:ui' show FramePhase, FrameTiming;

import 'motion_rules.dart';
import 'motion_watch_group.dart';
import 'motion_watch_record.dart';
import 'motion_watchdog_config.dart';

// Doc references only.
import 'motion_watchdog.dart' show MotionWatchdog;

// Partners kept per frame: only the heaviest, latest started can be the suspect, so a crowd costs no more than this.
const int _maxPartners = 8;

/// The [MotionWatchdog]'s counting and blame: which frames each group ran through, and whether it made them slow.
class MotionWatchJudge {
  /// Creates a judge that reads the watchdog's current config from [config].
  MotionWatchJudge(this._config);

  final MotionWatchdogConfig Function() _config;
  final FrameBaseline _base = FrameBaseline();

  /// Forgets the baseline.
  void clear() => _base.clear();

  /// Counts one frame, [slow] or not, for every group in [live] that ran through it, or for the baseline.
  void count(List<MotionWatchGroup> live, FrameTiming timing, {required bool slow}) {
    final from = timing.timestampInMicroseconds(FramePhase.vsyncStart);
    final to = timing.timestampInMicroseconds(FramePhase.rasterFinish);
    final through = [
      for (final group in live)
        if (group.record.covers(from, to)) group,
    ];
    // One that started or stopped inside the frame may have caused it, so then the frame is nobody's alone.
    final touched = live.where((group) => group.record.touches(from, to)).length;
    if (touched == 0) return _base.add(slow: slow);
    final suspects = through.length <= _maxPartners ? through : ([...through]..sort(_heavierFirst)).sublist(0, _maxPartners);
    for (final group in through) {
      group.record.addFrame(slow: slow, alone: touched == 1);
      for (final other in suspects) {
        if (!identical(other, group)) group.record.partners.add(other);
      }
    }
    if (through.isEmpty) return;
    for (final group in live) {
      if (!group.record.touches(from, to)) group.record.addWithout(slow: slow);
    }
  }

  // The heaviest kind first, then the one started last: the order the suspect is picked in.
  static int _heavierFirst(MotionWatchGroup a, MotionWatchGroup b) {
    final heavier = b.kind.index - a.kind.index;
    return heavier != 0 ? heavier : b.record.lastStart.compareTo(a.record.lastStart);
  }

  bool _heavy(int slow, int frames) {
    if (frames == 0) return false;
    final ratio = slow / frames;
    return ratio > _config().slowFrameRatio && ratio > _base.ratio * _config().baselineFactor;
  }

  /// Whether [group] made its frames slow, by the rules in the [MotionWatchdog] doc.
  bool blame(MotionWatchGroup group) {
    final record = group.record;
    // Enough frames to trust one side of the split between alone, together and without it.
    final enough = math.max(1, _config().minFrames ~/ 4);
    if (record.soloFrames >= enough) return _heavy(record.soloSlow, record.soloFrames);
    if (!_heavy(record.soloSlow + record.sharedSlow, record.counted)) return false;
    if (record.withoutFrames >= enough) return !_heavy(record.withoutSlow, record.withoutFrames);
    return identical(_suspect(group), group);
  }

  // Of animations that always ran together, the heaviest kind is cut first, then the one started last.
  MotionWatchGroup _suspect(MotionWatchGroup group) {
    var best = group;
    for (final partner in group.record.partners.whereType<MotionWatchGroup>()) {
      if (partner.members.isEmpty || partner.record.cap == MotionMode.still) continue;
      if (_heavierFirst(partner, best) < 0) best = partner;
    }
    return best;
  }
}
