import 'package:flutter/foundation.dart';

import '../../keys/device_groups.dart';
import '../device_enums.dart';
import '../device_live_state.dart';
import '../device_profile_state.dart';
import '../network/network_quality.dart';
import '../signal_demand.dart';
import '../rules/device_value.dart';

// Re-exported, so code that imported the groups from here before they moved to lib/keys still builds.
export '../../keys/device_groups.dart';

/// How a feature in the [DeviceBudget] runs right now, from least to most.
enum DeviceLoadMode {
  /// Left out: the device has no room for it now.
  skipped,

  /// Runs lighter, at its reduced share.
  reduced,

  /// Runs as designed.
  full,
}

/// What one feature costs and how much it matters, in percent, so no device numbers are needed.
///
/// [share] is the part of the strongest phone's capacity the feature uses while it runs (a video call 40,
/// confetti 10). [priority] 0..100 decides who keeps their room when the device has too little: the highest
/// goes first, and 100 is never skipped or cut back.
class DeviceLoad {
  /// Creates a load. [reducedShare] defaults to half of [share]; 0 means the feature has no lighter version.
  /// [group] is the short way to name one group; [groups] names several, such as a video with sound in both
  /// [DeviceGroups.video] and [DeviceGroups.audio]. Both may be given; the load is in all of them.
  const DeviceLoad({required this.share, required this.priority, this.reducedShare, this.group, this.groups = const {}, this.rotate})
    : assert(share >= 0 && share <= 100, 'share is a percent'),
      assert(priority >= 0 && priority <= 100, 'priority is a percent');

  /// Percent of the strongest phone's capacity used while running in full.
  final double share;

  /// Percent used while running reduced.
  final double? reducedShare;

  /// 0..100; 100 always runs in full.
  final double priority;

  /// A group with a limit on how many may run at once, such as [DeviceGroups.video]; the rest are skipped.
  final String? group;

  /// More groups the load is in; it counts against each one's limit and is skipped when any is full.
  final Set<String> groups;

  /// Every group the load is in: [group] and [groups] together.
  Set<String> get allGroups => group == null ? groups : {group!, ...groups};

  /// When set, members of its group that are skipped take turns: every [rotate] the one that waited longest
  /// plays in place of an older one, so each item gets to play for a while.
  final Duration? rotate;

  /// A copy with the given fields changed.
  DeviceLoad copyWith({double? share, double? priority, double? reducedShare}) => DeviceLoad(
    share: share ?? this.share,
    priority: priority ?? this.priority,
    reducedShare: reducedShare ?? this.reducedShare,
    group: group,
    groups: groups,
    rotate: rotate,
  );

  /// The share while reduced.
  double get lightShare => reducedShare ?? share / 2;

  /// Whether this load always runs in full.
  bool get essential => priority >= 100;

  // By value, so a load written inline in a build doesn't look new on every rebuild.
  @override
  bool operator ==(Object other) =>
      other is DeviceLoad &&
      other.share == share &&
      other.reducedShare == reducedShare &&
      other.priority == priority &&
      other.group == group &&
      setEquals(other.groups, groups) &&
      other.rotate == rotate;

  @override
  int get hashCode => Object.hash(share, reducedShare, priority, group, Object.hashAllUnordered(groups), rotate);
}

/// The app's features and how much of the device each one may take, all in percent.
class DeviceBudgetPreset {
  /// Creates a preset. Capacities are the percent of the strongest phone each tier can carry at once.
  const DeviceBudgetPreset({
    this.loads = const {},
    this.lowCapacity = 40,
    this.midCapacity = 70,
    this.highCapacity = 100,
    this.powerSaveCut = 15,
    this.lowBatteryCut = 10,
    this.lowBatteryLevel = 0.15,
    this.dataSaverCut = 0,
    this.poorNetworkCut = 0,
    this.groupLimits = const {DeviceGroups.video: DeviceValue(low: 1, mid: 2, high: 4), DeviceGroups.audio: DeviceValue(low: 2, mid: 4, high: 8)},
  });

  /// How many of each group may run at once, by tier. A hot or short-of-memory phone is on a lower tier,
  /// so it gets the lower limit. A group left out has no limit.
  final Map<String, DeviceValue<int>> groupLimits;

  /// Each feature's load, by the name it is started with.
  final Map<String, DeviceLoad> loads;

  /// Capacity of a low tier device, in percent of the strongest.
  final double lowCapacity;

  /// Capacity of a mid tier device, in percent of the strongest.
  final double midCapacity;

  /// Capacity of a high tier device, in percent of the strongest.
  final double highCapacity;

  /// Percent points taken off while battery saver is on.
  final double powerSaveCut;

  /// Percent points taken off while the battery is low and not charging.
  final double lowBatteryCut;

  /// The battery level (0..1) counted as low.
  final double lowBatteryLevel;

  /// Percent points taken off while data saver or Low Data Mode is on.
  final double dataSaverCut;

  /// Percent points taken off while the network quality is poor.
  final double poorNetworkCut;

  /// What the device can carry now, in percent of the strongest phone. Heat and memory
  /// pressure already lower the tier, so they count through it. A cut above 0 keeps
  /// its signal live (low battery: battery, data saver: network, poor network: the
  /// network quality); a cut of 0 starts nothing.
  double capacityFor(DeviceProfileState state) {
    final live = state.live;
    var capacity = switch (state.tier) {
      DeviceTier.low => lowCapacity,
      DeviceTier.mid => midCapacity,
      DeviceTier.high => highCapacity,
    };
    if (live.powerSave) capacity -= powerSaveCut;
    if (lowBatteryCut > 0) {
      SignalDemand.i.auto(DeviceSignalGroup.battery);
      final battery = peekBattery(live);
      if (battery.known && !battery.charging && battery.level < lowBatteryLevel) capacity -= lowBatteryCut;
    }
    if (dataSaverCut > 0) {
      SignalDemand.i.auto(DeviceSignalGroup.network);
      if (peekConnection(live).dataSaver) capacity -= dataSaverCut;
    }
    if (poorNetworkCut > 0 && live.networkQuality == NetworkQuality.poor) capacity -= poorNetworkCut;
    return capacity < 0 ? 0 : capacity;
  }
}
