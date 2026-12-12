/// Budget group names the kit knows a default limit for (`DeviceBudgetPreset.groupLimits`).
///
/// Apps may add their own group names; keep them as constants beside these, never inline.
abstract final class DeviceGroups {
  /// Videos playing at once; each holds a hardware decoder and heats the phone.
  static const String video = 'video';

  /// Sounds playing at once.
  static const String audio = 'audio';
}
