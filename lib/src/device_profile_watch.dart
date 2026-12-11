import 'device_enums.dart';
import 'device_profile.dart';
import 'signal_demand.dart';

/// Starts and stops the live listener groups by hand.
///
/// Most apps never need this: rules, presets, the budget and reads of
/// `DeviceLiveState.battery`, `.connection` and `.accessibility` start their
/// group on first use and keep it for the session. Watch a group when code
/// the kit can't see (a `DeviceRule.when`, the delegate) needs it live
/// before its first read.
extension DeviceProfileWatch on DeviceProfile {
  /// Keeps [groups] live until [unwatch]; safe before `init` and after `dispose`.
  void watch(Set<DeviceSignalGroup> groups) => SignalDemand.i.watch(groups);

  /// Takes back [watch] for [groups]; a group the kit itself uses stays live.
  void unwatch(Set<DeviceSignalGroup> groups) => SignalDemand.i.unwatch(groups);

  /// The groups whose live listeners are wanted now.
  Set<DeviceSignalGroup> get watchedGroups => SignalDemand.i.wanted;
}
