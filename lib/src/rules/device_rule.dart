import '../device_enums.dart';
import '../device_live_state.dart';
import '../device_profile_state.dart';
import '../network/network_quality.dart';
import '../signal_demand.dart';
import 'device_resolver.dart';

/// Whether something may run, from the tier and the live conditions.
///
/// Every condition is off by default, so a rule names only what matters:
/// `DeviceRule(minTier: DeviceTier.mid, offOnPowerSave: true)`.
class DeviceRule implements DeviceResolver<bool> {
  /// Creates a rule.
  const DeviceRule({
    this.minTier = DeviceTier.low,
    this.maxTier = DeviceTier.high,
    this.offOnPowerSave = false,
    this.offWhenHot = false,
    this.offOnMetered = false,
    this.offOnDataSaver = false,
    this.offOnLowBattery = false,
    this.lowBatteryLevel = 0.2,
    this.offOnReduceMotion = false,
    this.offOnLowStorage = false,
    this.offOnPoorNetwork = false,
    this.when,
  });

  /// Allowed from this tier up.
  final DeviceTier minTier;

  /// Allowed up to this tier.
  final DeviceTier maxTier;

  /// Off while battery saver or Low Power Mode is on.
  final bool offOnPowerSave;

  /// Off while the device is hot or critical.
  final bool offWhenHot;

  /// Off on a metered network (mobile data, a hotspot).
  final bool offOnMetered;

  /// Off while Data Saver or Low Data Mode is on.
  final bool offOnDataSaver;

  /// Off while the battery is below [lowBatteryLevel] and not charging.
  final bool offOnLowBattery;

  /// The level 0..1 under which [offOnLowBattery] applies.
  final double lowBatteryLevel;

  /// Off while motion is off (reduce motion, or animations off on the phone).
  final bool offOnReduceMotion;

  /// Off while free disk space is low.
  final bool offOnLowStorage;

  /// Off while the network quality is poor.
  final bool offOnPoorNetwork;

  /// Your own last check, asked only when everything else allows; use a
  /// top-level or static function to keep the rule `const`.
  ///
  /// The kit can't see inside it: its first read of `state.live.battery`,
  /// `.connection` or `.accessibility` starts that group's live listener, and
  /// until then the value is the last snapshot. Call
  /// `DeviceProfile.i.watch({...})` at startup to have it live from the start.
  final bool Function(DeviceProfileState state)? when;

  /// Whether the rule allows it under [state].
  @override
  bool resolve(DeviceProfileState state) {
    // Asked before the tier check, so the group is live by the time the tier allows it.
    if (offOnLowBattery) SignalDemand.i.auto(DeviceSignalGroup.battery);
    if (offOnMetered || offOnDataSaver) SignalDemand.i.auto(DeviceSignalGroup.network);
    if (offOnPoorNetwork) SignalDemand.i.autoQuality();
    if (state.tier.index < minTier.index || state.tier.index > maxTier.index) return false;
    final live = state.live;
    if (offOnPowerSave && live.powerSave) return false;
    if (offWhenHot && live.thermal.index >= DeviceThermal.hot.index) return false;
    if (offOnMetered && peekConnection(live).metered) return false;
    if (offOnDataSaver && peekConnection(live).dataSaver) return false;
    if (offOnLowBattery && peekBattery(live).isLow(lowBatteryLevel)) return false;
    if (offOnReduceMotion && state.motion == MotionLevel.off) return false;
    if (offOnLowStorage && state.lowStorage) return false;
    if (offOnPoorNetwork && peekNetworkQuality(live) == NetworkQuality.poor) return false;
    return when?.call(state) ?? true;
  }
}
