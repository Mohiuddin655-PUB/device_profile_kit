import '../../keys/device_profile_keys.dart';
import 'cellular_generation.dart';
import 'spec_map.dart';

/// The kind of network the device uses.
enum DeviceConnectionType {
  /// Not read (web, desktop, or the read failed).
  unknown(''),

  /// No connection.
  none(DeviceProfileKeys.networkNone),

  /// Wi-Fi.
  wifi(DeviceProfileKeys.networkWifi),

  /// Mobile data.
  cellular(DeviceProfileKeys.networkCellular),

  /// Wired Ethernet.
  ethernet(DeviceProfileKeys.networkEthernet),

  /// Any other link, such as a VPN or Bluetooth.
  other(DeviceProfileKeys.networkOther);

  const DeviceConnectionType(this.key);

  /// The native value.
  final String key;

  /// The type for a native value; [unknown] for anything else.
  static DeviceConnectionType fromKey(String key) {
    for (final type in values) {
      if (type.key == key) return type;
    }
    return unknown;
  }
}

/// The network type, whether data should be spared, and the system's guess at its speed.
///
/// The speed guess ([downKbps], [upKbps]) moves all the time, so it is left out of equality: only the
/// `NetworkQuality` made from it wakes listeners.
class DeviceConnection {
  /// Creates a connection reading; the defaults mean unknown and unmetered.
  const DeviceConnection({
    this.type = DeviceConnectionType.unknown,
    this.metered = false,
    this.dataSaver = false,
    this.downKbps = 0,
    this.upKbps = 0,
    this.generation = CellularGeneration.unknown,
  });

  /// Reads the connection from a native spec map.
  factory DeviceConnection.fromMap(Map<Object?, Object?> map) => DeviceConnection(
    type: DeviceConnectionType.fromKey(readString(map, DeviceProfileKeys.networkType)),
    metered: readBool(map, DeviceProfileKeys.metered),
    dataSaver: readBool(map, DeviceProfileKeys.dataSaver),
    downKbps: readInt(map, DeviceProfileKeys.linkDownKbps),
    upKbps: readInt(map, DeviceProfileKeys.linkUpKbps),
    generation: CellularGeneration.fromKey(readString(map, DeviceProfileKeys.cellularGeneration)),
  );

  /// The network in use.
  final DeviceConnectionType type;

  /// The network costs money per byte (mobile data, a hotspot).
  final bool metered;

  /// Android Data Saver or iOS Low Data Mode is on for this app.
  final bool dataSaver;

  /// Android's estimate of the download speed in kbps; 0 when unknown (always on iOS).
  final int downKbps;

  /// Android's estimate of the upload speed in kbps; 0 when unknown (always on iOS).
  final int upKbps;

  /// The cellular radio's generation (iOS); it says something about speed only while [type] is cellular.
  final CellularGeneration generation;

  /// Whether the device is known to be offline.
  bool get offline => type == DeviceConnectionType.none;

  /// A copy with the given fields changed.
  DeviceConnection copyWith({DeviceConnectionType? type, bool? metered, bool? dataSaver, int? downKbps, int? upKbps, CellularGeneration? generation}) =>
      DeviceConnection(
        type: type ?? this.type,
        metered: metered ?? this.metered,
        dataSaver: dataSaver ?? this.dataSaver,
        downKbps: downKbps ?? this.downKbps,
        upKbps: upKbps ?? this.upKbps,
        generation: generation ?? this.generation,
      );

  /// The same keys the native side uses.
  Map<String, Object?> toJson() => {
    DeviceProfileKeys.networkType: type.key,
    DeviceProfileKeys.metered: metered,
    DeviceProfileKeys.dataSaver: dataSaver,
    DeviceProfileKeys.linkDownKbps: downKbps,
    DeviceProfileKeys.linkUpKbps: upKbps,
    DeviceProfileKeys.cellularGeneration: generation.key,
  };

  @override
  bool operator ==(Object other) =>
      other is DeviceConnection && other.type == type && other.metered == metered && other.dataSaver == dataSaver && other.generation == generation;

  @override
  int get hashCode => Object.hash(type, metered, dataSaver, generation);
}
