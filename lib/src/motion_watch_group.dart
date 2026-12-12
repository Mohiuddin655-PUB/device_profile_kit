import 'motion_rules.dart';
import 'motion_watch_record.dart';
import 'motion_watch_target.dart';

/// Every watched animation under one label, judged, cut and let back as one; or a single unlabelled animation.
///
/// Identical tiles that share a label are cut together, and a screen opened again starts at the cut its label
/// earned, because the group outlives its members for the session.
class MotionWatchGroup implements MotionWatchTarget {
  /// Creates a group for [key]: the label, or the animation itself when it has none.
  MotionWatchGroup(this.key, this.watchLabel, this.kind);

  /// What finds it again: the label, or the one animation it watches.
  final Object key;

  @override
  final String watchLabel;

  @override
  final MotionClass kind;

  /// How frames went while any of its members ran, and the cut they share.
  final MotionWatchRecord record = MotionWatchRecord();

  /// The animations watched now.
  final Set<MotionWatchTarget> members = {};

  final Set<MotionWatchTarget> _moving = {};

  /// Whether it has a label, so it is kept after its last member leaves.
  bool get named => key is String;

  @override
  bool get isAnimating => members.any((member) => member.isAnimating);

  @override
  void capMotion(MotionMode cap) {
    // A copy, as a member may leave the group when it is cut.
    for (final member in [...members]) {
      member.capMotion(cap);
    }
  }

  /// [member] started or stopped moving at [at]; the group runs while any member does.
  void mark(MotionWatchTarget member, {required bool running, required int at}) {
    running ? _moving.add(member) : _moving.remove(member);
    _moving.isEmpty ? record.stopped(at) : record.started(at);
  }

  /// Asks every member whether it moves, for those that don't say so themselves.
  void sample(int at) {
    for (final member in members) {
      member.isAnimating ? _moving.add(member) : _moving.remove(member);
    }
    _moving.isEmpty ? record.stopped(at) : record.started(at);
  }

  /// [member] is no longer watched; a group left empty forgets its frames but keeps its cut.
  void leave(MotionWatchTarget member, int at) {
    members.remove(member);
    mark(member, running: false, at: at);
    if (members.isEmpty) record.clearCounts();
  }
}
