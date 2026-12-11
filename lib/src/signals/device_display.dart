import '../../keys/device_profile_keys.dart';
import 'spec_map.dart';

/// The built-in display.
class DeviceDisplay {
  /// Creates a display reading; zeros mean unknown.
  const DeviceDisplay({this.refreshRate = 0, this.width = 0, this.height = 0, this.pixelRatio = 0});

  /// Reads the display from a native spec map.
  factory DeviceDisplay.fromMap(Map<Object?, Object?> map) => DeviceDisplay(
    refreshRate: readDouble(map, DeviceProfileKeys.refreshRate),
    width: readDouble(map, DeviceProfileKeys.screenWidth),
    height: readDouble(map, DeviceProfileKeys.screenHeight),
    pixelRatio: readDouble(map, DeviceProfileKeys.pixelRatio),
  );

  /// The highest refresh rate the panel supports, in Hz.
  final double refreshRate;

  /// Screen width in logical pixels, in the orientation it was read.
  final double width;

  /// Screen height in logical pixels, in the orientation it was read.
  final double height;

  /// Physical pixels per logical pixel.
  final double pixelRatio;

  /// The shorter side in logical pixels, the same in any orientation.
  double get shortestSide => width < height ? width : height;

  /// The same keys the native side uses.
  Map<String, Object?> toJson() => {
    DeviceProfileKeys.refreshRate: refreshRate,
    DeviceProfileKeys.screenWidth: width,
    DeviceProfileKeys.screenHeight: height,
    DeviceProfileKeys.pixelRatio: pixelRatio,
  };

  @override
  bool operator ==(Object other) =>
      other is DeviceDisplay && other.refreshRate == refreshRate && other.width == width && other.height == height && other.pixelRatio == pixelRatio;

  @override
  int get hashCode => Object.hash(refreshRate, width, height, pixelRatio);
}
