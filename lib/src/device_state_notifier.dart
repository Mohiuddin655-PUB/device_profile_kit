import 'package:flutter/foundation.dart';

import 'device_profile_state.dart';

/// Holds `DeviceProfile.i`'s snapshot.
///
/// Key replacements change answers without changing the snapshot, so listeners need a nudge. An equal snapshot
/// (only drifting specs changed) still replaces the stored one, quietly, so its fresher values stay readable.
class DeviceStateNotifier extends ChangeNotifier implements ValueListenable<DeviceProfileState> {
  DeviceProfileState _value = const DeviceProfileState();

  @override
  DeviceProfileState get value => _value;

  /// Stores [next]; listeners hear only if it differs.
  set value(DeviceProfileState next) {
    final changed = next != _value;
    _value = next;
    if (changed) notifyListeners();
  }

  /// Tells listeners without a new snapshot.
  void ping() => notifyListeners();
}
