import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:device_profile_kit/src/device_profile_engine.dart';
import 'package:device_profile_kit/src/signal_demand.dart';
import 'package:flutter_test/flutter_test.dart';

import 'engine_fakes.dart';

const DeviceSpecs _onWifi = DeviceSpecs(
  platform: DeviceProfileKeys.platformAndroid,
  connection: DeviceConnection(type: DeviceConnectionType.wifi, downKbps: 20000),
);

typedef _Started = ({DeviceProfileEngine engine, FakeChannel channel, RecordingDelegate delegate, List<DeviceProfileState> states});

Future<_Started> _start() async {
  final channel = FakeChannel([_onWifi]);
  final delegate = RecordingDelegate();
  final states = <DeviceProfileState>[];
  final engine = engineOn(channel, delegate, states);
  addTearDown(engine.dispose);
  await engine.start();
  SignalDemand.i.onQuality = engine.requality;
  addTearDown(() => SignalDemand.i.onQuality = null);
  return (engine: engine, channel: channel, delegate: delegate, states: states);
}

NetworkQuality _quality(_Started kit) => NetworkQuality.values.byName(kit.states.last.live.toJson()[DeviceProfileJsonKeys.networkQuality]! as String);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Demand lasts for the session, so this must run first in this file.
  test('nothing starts until the quality is read', () async {
    final kit = await _start();
    kit.states.last.live
      ..thermal
      ..powerSave;
    expect(SignalDemand.i.qualityWanted, isFalse);
    expect(SignalDemand.i.wanted, isNot(contains(DeviceSignalGroup.network)));
    expect(_quality(kit), NetworkQuality.unknown);

    expect(kit.states.last.live.networkQuality, NetworkQuality.unknown);
    expect(SignalDemand.i.wanted, contains(DeviceSignalGroup.network));
    await Future<void>.delayed(Duration.zero);
    expect(_quality(kit), NetworkQuality.excellent);
    expect(kit.delegate.changes.last, DeviceProfileReason.networkQuality);
  });

  test('a speed estimate that moves inside its level wakes no one', () async {
    final kit = await _start();
    expect(_quality(kit), NetworkQuality.excellent);
    kit.channel.signal(DeviceProfileKeys.linkDownKbps, 15000);
    await Future<void>.delayed(Duration.zero);
    expect(kit.states.last.live.connection.downKbps, 15000);
    expect(kit.delegate.changes, [DeviceProfileReason.initial]);

    kit.channel.signal(DeviceProfileKeys.linkDownKbps, 3000);
    await Future<void>.delayed(Duration.zero);
    expect(_quality(kit), NetworkQuality.good);
    expect(kit.delegate.changes.last, DeviceProfileReason.network);
  });

  test('requests that keep the level make no snapshot', () async {
    final kit = await _start();
    final before = kit.states.length;
    for (var n = 0; n < 5; n++) {
      kit.engine.reportNetworkSample(latency: const Duration(milliseconds: 80));
    }
    expect(kit.states.length, before);

    for (var n = 0; n < 6; n++) {
      kit.engine.reportNetworkFailure();
    }
    expect(_quality(kit), NetworkQuality.poor);
    expect(kit.delegate.changes, [DeviceProfileReason.initial, DeviceProfileReason.networkQuality]);
  });

  test('offline wins, and requests made offline change nothing', () async {
    final kit = await _start();
    kit.channel.signal(DeviceProfileKeys.networkType, DeviceProfileKeys.networkNone);
    await Future<void>.delayed(Duration.zero);
    expect(_quality(kit), NetworkQuality.offline);
    final before = kit.states.length;
    kit.engine.reportNetworkFailure();
    expect(kit.states.length, before);
  });

  test('an override forces the quality', () async {
    final kit = await _start();
    kit.engine.setOverride(const DeviceOverride(networkQuality: NetworkQuality.poor));
    expect(_quality(kit), NetworkQuality.poor);
    kit.engine.setOverride(const DeviceOverride(connectionType: DeviceConnectionType.none));
    expect(_quality(kit), NetworkQuality.offline);
    kit.engine.setOverride(null);
    expect(_quality(kit), NetworkQuality.excellent);
  });
}
