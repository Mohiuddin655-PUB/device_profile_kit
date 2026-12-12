import '../keys/device_profile_keys.dart';
import 'device_enums.dart';
import 'device_live_state.dart';
import 'device_profile_channel.dart';
import 'signals/cellular_generation.dart';
import 'signals/device_connection.dart';

/// [live] after [signal], with the reason to report; null when the signal
/// is unknown, malformed or handled elsewhere (memory pressure).
({DeviceLiveState live, DeviceProfileReason reason})? applySignal(DeviceLiveState live, DeviceSignal signal) {
  final value = signal.value;
  return switch (signal.type) {
    DeviceProfileKeys.thermal when value is num => (live: live.copyWith(thermal: DeviceThermal.fromLevel(value.toInt())), reason: DeviceProfileReason.thermal),
    DeviceProfileKeys.powerSave when value is bool => (live: live.copyWith(powerSave: value), reason: DeviceProfileReason.powerSave),
    DeviceProfileKeys.reduceMotion when value is bool => (live: live.copyWith(reduceMotion: value), reason: DeviceProfileReason.motion),
    DeviceProfileKeys.animationScale when value is num => (live: live.copyWith(animationScale: value.toDouble()), reason: DeviceProfileReason.motion),
    DeviceProfileKeys.batteryLevel when value is num => (
      live: live.copyWith(battery: peekBattery(live).copyWith(level: value.toDouble())),
      reason: DeviceProfileReason.battery,
    ),
    DeviceProfileKeys.charging when value is bool => (
      live: live.copyWith(battery: peekBattery(live).copyWith(charging: value)),
      reason: DeviceProfileReason.battery,
    ),
    DeviceProfileKeys.networkType when value is String => (
      live: live.copyWith(connection: peekConnection(live).copyWith(type: DeviceConnectionType.fromKey(value))),
      reason: DeviceProfileReason.network,
    ),
    DeviceProfileKeys.metered when value is bool => (
      live: live.copyWith(connection: peekConnection(live).copyWith(metered: value)),
      reason: DeviceProfileReason.network,
    ),
    DeviceProfileKeys.dataSaver when value is bool => (
      live: live.copyWith(connection: peekConnection(live).copyWith(dataSaver: value)),
      reason: DeviceProfileReason.network,
    ),
    DeviceProfileKeys.linkDownKbps when value is num => (
      live: live.copyWith(connection: peekConnection(live).copyWith(downKbps: value.toInt())),
      reason: DeviceProfileReason.network,
    ),
    DeviceProfileKeys.linkUpKbps when value is num => (
      live: live.copyWith(connection: peekConnection(live).copyWith(upKbps: value.toInt())),
      reason: DeviceProfileReason.network,
    ),
    DeviceProfileKeys.cellularGeneration when value is String => (
      live: live.copyWith(connection: peekConnection(live).copyWith(generation: CellularGeneration.fromKey(value))),
      reason: DeviceProfileReason.network,
    ),
    DeviceProfileKeys.boldText when value is bool => (
      live: live.copyWith(accessibility: peekAccessibility(live).copyWith(boldText: value)),
      reason: DeviceProfileReason.accessibility,
    ),
    DeviceProfileKeys.highContrast when value is bool => (
      live: live.copyWith(accessibility: peekAccessibility(live).copyWith(highContrast: value)),
      reason: DeviceProfileReason.accessibility,
    ),
    DeviceProfileKeys.fontScale when value is num => (
      live: live.copyWith(accessibility: peekAccessibility(live).copyWith(fontScale: value.toDouble())),
      reason: DeviceProfileReason.accessibility,
    ),
    _ => null,
  };
}
