import '../keys/device_profile_keys.dart';
import 'device_live_state.dart';
import 'device_profile_channel.dart';
import 'device_specs.dart';
import 'live_signals.dart';
import 'spec_drift.dart';

// Refreshed keys that are also live signals; the battery level is left out, as it only counts by its 5% step.
const List<String> _liveKeys = [
  DeviceProfileKeys.thermal,
  DeviceProfileKeys.powerSave,
  DeviceProfileKeys.reduceMotion,
  DeviceProfileKeys.animationScale,
  DeviceProfileKeys.boldText,
  DeviceProfileKeys.highContrast,
  DeviceProfileKeys.fontScale,
  DeviceProfileKeys.networkType,
  DeviceProfileKeys.metered,
  DeviceProfileKeys.dataSaver,
  DeviceProfileKeys.linkDownKbps,
  DeviceProfileKeys.linkUpKbps,
  DeviceProfileKeys.cellularGeneration,
  DeviceProfileKeys.charging,
];

/// [live] with the live values a refresh read, applied as their signals would be, so a change missed while
/// the app was suspended is picked up on resume. Keys the refresh left out (an older native side, or iOS
/// before its network path is known) keep what the signals said.
DeviceLiveState applyFresh(DeviceLiveState live, Map<Object?, Object?> fresh, DeviceSpecs specs) {
  var next = live;
  for (final key in _liveKeys) {
    if (!fresh.containsKey(key)) continue;
    final signal = DeviceSignal.fromEvent({DeviceProfileKeys.signalType: key, DeviceProfileKeys.signalValue: fresh[key]});
    final applied = signal == null ? null : applySignal(next, signal);
    if (applied != null) next = applied.live;
  }
  final battery = peekBattery(next);
  if (!fresh.containsKey(DeviceProfileKeys.batteryLevel) || batteryStep(battery) == batteryStep(specs.battery)) return next;
  return next.copyWith(battery: battery.copyWith(level: specs.battery.level));
}
