import 'package:flutter/services.dart';

import '../keys/device_profile_keys.dart';
import 'device_specs.dart';

/// One live condition change from the native side.
class DeviceSignal {
  const DeviceSignal._(this.type, this.value);

  /// The signal in a native event, or null when the event is not a signal.
  static DeviceSignal? fromEvent(Object? event) {
    if (event is! Map) return null;
    final type = event[DeviceProfileKeys.signalType];
    if (type is! String) return null;
    return DeviceSignal._(type, event[DeviceProfileKeys.signalValue]);
  }

  /// One of the signal types in [DeviceProfileKeys].
  final String type;

  /// The new value: bool, int or double depending on [type].
  final Object? value;
}

/// Plain method and event channels to the native side.
class DeviceProfileChannel {
  /// Creates the channel wrapper.
  const DeviceProfileChannel();

  static const MethodChannel _method = MethodChannel(DeviceProfileKeys.methodChannel);
  static const EventChannel _signals = EventChannel(DeviceProfileKeys.signalsChannel);

  /// Reads the device's specs.
  Future<DeviceSpecs> specs() async {
    final map = await _method.invokeMapMethod<Object?, Object?>(DeviceProfileKeys.specsMethod);
    return DeviceSpecs.fromMap(map ?? const <Object?, Object?>{});
  }

  /// Live condition changes; listening starts the native observers.
  Stream<DeviceSignal> signals() => _signals.receiveBroadcastStream().map(DeviceSignal.fromEvent).where((s) => s != null).cast<DeviceSignal>();
}
