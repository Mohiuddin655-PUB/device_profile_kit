import 'dart:ui';

import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const MethodChannel _method = MethodChannel(DeviceProfileKeys.methodChannel);
const EventChannel _signals = EventChannel(DeviceProfileKeys.signalsChannel);

TestDefaultBinaryMessenger get _messenger => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

/// Starts `DeviceProfile.i` on mocked channels that answer nothing, so it keeps its mid defaults.
Future<void> startKit({DeviceBudgetPreset budget = const DeviceBudgetPreset()}) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  _messenger.setMockMethodCallHandler(_method, (_) async => null);
  _messenger.setMockStreamHandler(_signals, MockStreamHandler.inline(onListen: (_, _) {}));
  await DeviceProfile.i.init(budget: budget);
}

/// Puts every singleton back as it was before [startKit].
void stopKit() {
  DeviceBudget.i.resetForTest();
  MotionWatchdog.i.resetForTest();
  DeviceProfile.i
    ..clearOverride()
    ..setKeys(const {}, replace: true)
    ..dispose();
  _messenger.setMockMethodCallHandler(_method, null);
  _messenger.setMockStreamHandler(_signals, null);
}

/// A snapshot on [tier] under [live], as the policy would make it.
DeviceProfileState stateOf(DeviceTier tier, {DeviceLiveState live = const DeviceLiveState(), DeviceSpecs specs = const DeviceSpecs()}) =>
    const DeviceProfilePolicy().resolve(specs: specs, baseTier: tier, live: live);

/// A frame whose build took [build] and raster took [raster].
FrameTiming frame(Duration build, {Duration raster = Duration.zero}) {
  final b = build.inMicroseconds;
  final r = raster.inMicroseconds;
  return FrameTiming(vsyncStart: 0, buildStart: 0, buildFinish: b, rasterStart: b, rasterFinish: b + r, rasterFinishWallTime: b + r);
}

/// A frame from [startUs] (timeline microseconds) whose build took [build] and raster took [raster].
FrameTiming frameAt(int startUs, Duration build, {Duration raster = Duration.zero}) {
  final b = startUs + build.inMicroseconds;
  final r = b + raster.inMicroseconds;
  return FrameTiming(vsyncStart: startUs, buildStart: startUs, buildFinish: b, rasterStart: b, rasterFinish: r, rasterFinishWallTime: r);
}
