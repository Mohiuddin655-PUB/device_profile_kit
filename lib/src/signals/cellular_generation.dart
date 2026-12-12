import '../../keys/device_profile_keys.dart';

/// The cellular radio's generation, as iOS reports it; Android leaves it [unknown] because reading it there
/// needs a phone permission.
enum CellularGeneration {
  /// Not read: Android, Wi-Fi only, no SIM, or the simulator.
  unknown(''),

  /// GPRS, EDGE or CDMA 1x.
  gen2(DeviceProfileKeys.generation2g),

  /// UMTS, HSPA or EV-DO.
  gen3(DeviceProfileKeys.generation3g),

  /// LTE.
  gen4(DeviceProfileKeys.generation4g),

  /// NR.
  gen5(DeviceProfileKeys.generation5g);

  const CellularGeneration(this.key);

  /// The native value.
  final String key;

  /// The generation for a native value; [unknown] for anything else.
  static CellularGeneration fromKey(String key) {
    for (final generation in values) {
      if (generation.key == key) return generation;
    }
    return unknown;
  }
}
