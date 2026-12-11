import '../../keys/device_profile_keys.dart';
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

/// The network type and whether data should be spared.
class DeviceConnection {
  /// Creates a connection reading; the defaults mean unknown and unmetered.
  const DeviceConnection({this.type = DeviceConnectionType.unknown, this.metered = false, this.dataSaver = false});

  /// Reads the connection from a native spec map.
  factory DeviceConnection.fromMap(Map<Object?, Object?> map) => DeviceConnection(
    type: DeviceConnectionType.fromKey(readString(map, DeviceProfileKeys.networkType)),
    metered: readBool(map, DeviceProfileKeys.metered),
    dataSaver: readBool(map, DeviceProfileKeys.dataSaver),
  );

  /// The network in use.
  final DeviceConnectionType type;

  /// The network costs money per byte (mobile data, a hotspot).
  final bool metered;

  /// Android Data Saver or iOS Low Data Mode is on for this app.
  final bool dataSaver;

  /// Whether the device is known to be offline.
  bool get offline => type == DeviceConnectionType.none;

  /// A copy with the given fields changed.
  DeviceConnection copyWith({DeviceConnectionType? type, bool? metered, bool? dataSaver}) =>
      DeviceConnection(type: type ?? this.type, metered: metered ?? this.metered, dataSaver: dataSaver ?? this.dataSaver);

  /// The same keys the native side uses.
  Map<String, Object?> toJson() => {DeviceProfileKeys.networkType: type.key, DeviceProfileKeys.metered: metered, DeviceProfileKeys.dataSaver: dataSaver};

  @override
  bool operator ==(Object other) => other is DeviceConnection && other.type == type && other.metered == metered && other.dataSaver == dataSaver;

  @override
  int get hashCode => Object.hash(type, metered, dataSaver);
}
