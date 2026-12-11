import '../../keys/device_profile_keys.dart';
import 'spec_map.dart';

/// Text and contrast settings the user chose.
class DeviceAccessibility {
  /// Creates an accessibility reading; the defaults are the system defaults.
  const DeviceAccessibility({this.boldText = false, this.highContrast = false, this.fontScale = 1});

  /// Reads the settings from a native spec map.
  factory DeviceAccessibility.fromMap(Map<Object?, Object?> map) => DeviceAccessibility(
    boldText: readBool(map, DeviceProfileKeys.boldText),
    highContrast: readBool(map, DeviceProfileKeys.highContrast),
    fontScale: readDouble(map, DeviceProfileKeys.fontScale, fallback: 1),
  );

  /// Bold text is on (Android 12+, iOS).
  final bool boldText;

  /// High-contrast text (Android, best effort) or Increase Contrast (iOS) is on.
  final bool highContrast;

  /// The system text scale; 1 by default.
  final double fontScale;

  /// A copy with the given fields changed.
  DeviceAccessibility copyWith({bool? boldText, bool? highContrast, double? fontScale}) =>
      DeviceAccessibility(boldText: boldText ?? this.boldText, highContrast: highContrast ?? this.highContrast, fontScale: fontScale ?? this.fontScale);

  /// The same keys the native side uses.
  Map<String, Object?> toJson() => {DeviceProfileKeys.boldText: boldText, DeviceProfileKeys.highContrast: highContrast, DeviceProfileKeys.fontScale: fontScale};

  @override
  bool operator ==(Object other) =>
      other is DeviceAccessibility && other.boldText == boldText && other.highContrast == highContrast && other.fontScale == fontScale;

  @override
  int get hashCode => Object.hash(boldText, highContrast, fontScale);
}
