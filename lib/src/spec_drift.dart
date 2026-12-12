import '../keys/device_profile_keys.dart';
import 'device_specs.dart';
import 'signals/device_battery.dart';

/// Whether [a] and [b] give the same tier: the values the tier is classified from are equal.
bool sameTierInputs(DeviceSpecs a, DeviceSpecs b) =>
    a.platform == b.platform &&
    a.sdkInt == b.sdkInt &&
    a.totalRamBytes == b.totalRamBytes &&
    a.lowRamDevice == b.lowRamDevice &&
    a.heapLimitMb == b.heapLimitMb &&
    a.cpuCores == b.cpuCores &&
    a.cpuMaxFreqMhz == b.cpuMaxFreqMhz &&
    a.is64Bit == b.is64Bit &&
    a.mediaPerformanceClass == b.mediaPerformanceClass;

/// The 5% step [battery]'s level is in; -1 when unknown.
int batteryStep(DeviceBattery battery) => battery.known ? (battery.level * 20).floor() : -1;

// Available RAM, free disk and the link speed estimate change all the time; free disk only matters through
// `lowStorage` and the speed through the network quality, which the snapshot carries itself. The battery only
// matters by its 5% step.
List<Object?> _settled(DeviceSpecs specs) {
  final json = specs.toJson()
    ..remove(DeviceProfileKeys.availableRamBytes)
    ..remove(DeviceProfileKeys.freeDiskBytes)
    ..remove(DeviceProfileKeys.linkDownKbps)
    ..remove(DeviceProfileKeys.linkUpKbps)
    ..[DeviceProfileKeys.batteryLevel] = batteryStep(specs.battery);
  return [
    for (final entry in json.entries) ...[entry.key, entry.value],
  ];
}

/// Whether [a] and [b] differ only in values that drift by themselves (available RAM, free disk, the link speed
/// estimate, the battery within its 5% step), so a snapshot made from either means the same.
bool sameSettledSpecs(DeviceSpecs a, DeviceSpecs b) {
  if (identical(a, b)) return true;
  final left = _settled(a);
  final right = _settled(b);
  if (left.length != right.length) return false;
  for (var n = 0; n < left.length; n++) {
    if (left[n] != right[n]) return false;
  }
  return true;
}

/// A hash that agrees with [sameSettledSpecs].
int settledSpecsHash(DeviceSpecs specs) => Object.hashAll(_settled(specs));
