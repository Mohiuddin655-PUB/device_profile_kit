import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:device_profile_kit/src/network/network_quality_meter.dart';
import 'package:flutter_test/flutter_test.dart';

const DeviceConnection _wifi = DeviceConnection(type: DeviceConnectionType.wifi);
const DeviceConnection _offline = DeviceConnection(type: DeviceConnectionType.none);
const Duration _fast = Duration(milliseconds: 100);
const Duration _slow = Duration(milliseconds: 1000);

class _Clock {
  Duration now = Duration.zero;
}

NetworkQualityMeter _meter(_Clock clock, {NetworkQualityConfig config = const NetworkQualityConfig(), void Function()? onExpire}) =>
    NetworkQualityMeter(config: config, clock: () => clock.now, onExpire: onExpire);

void _add(NetworkQualityMeter meter, Duration latency, {int times = 1, DeviceConnection on = _wifi, int? bytes, Duration? transfer}) {
  for (var n = 0; n < times; n++) {
    meter.add(on, latency: latency, bytes: bytes, transfer: transfer);
  }
}

void main() {
  test('is unknown with no requests and no estimate', () {
    expect(_meter(_Clock()).levelFor(_wifi), NetworkQuality.unknown);
  });

  test('takes the median latency, so one slow request does not count', () {
    final meter = _meter(_Clock());
    _add(meter, _fast, times: 2);
    _add(meter, const Duration(seconds: 5));
    expect(meter.levelFor(_wifi), NetworkQuality.excellent);
  });

  test('the latency bounds give each level', () {
    for (final (ms, level) in const [(150, NetworkQuality.excellent), (400, NetworkQuality.good), (1200, NetworkQuality.fair), (1201, NetworkQuality.poor)]) {
      final meter = _meter(_Clock());
      _add(meter, Duration(milliseconds: ms), times: 3);
      expect(meter.levelFor(_wifi), level, reason: '$ms ms');
    }
  });

  test('uses the estimate until there are enough requests', () {
    final meter = _meter(_Clock());
    const estimated = DeviceConnection(type: DeviceConnectionType.wifi, downKbps: 600);
    _add(meter, _fast, times: 2);
    expect(meter.levelFor(estimated), NetworkQuality.fair);
    _add(meter, _fast);
    expect(meter.levelFor(estimated), NetworkQuality.excellent);
  });

  test('large responses count their speed, and the worse of speed and latency wins', () {
    final meter = _meter(_Clock());
    // 1 MB in 2 s is about 4200 kbps: good, while the latency alone is excellent.
    _add(meter, _fast, times: 2, bytes: 1024 * 1024, transfer: const Duration(seconds: 2));
    _add(meter, _fast);
    expect(meter.levelFor(_wifi), NetworkQuality.good);
  });

  test('small responses say nothing about speed', () {
    final meter = _meter(_Clock());
    _add(meter, _fast, times: 3, bytes: 1000, transfer: const Duration(seconds: 1));
    expect(meter.levelFor(_wifi), NetworkQuality.excellent);
  });

  test('failures count as poor once they are the median', () {
    final meter = _meter(_Clock());
    _add(meter, _fast);
    meter
      ..addFailure(_wifi)
      ..addFailure(_wifi);
    expect(meter.levelFor(_wifi), NetworkQuality.poor);

    final once = _meter(_Clock());
    _add(once, _fast, times: 2);
    once.addFailure(_wifi);
    expect(once.levelFor(_wifi), NetworkQuality.excellent);
  });

  test('keeps only the latest requests', () {
    final meter = _meter(_Clock());
    for (var n = 0; n < 20; n++) {
      meter.addFailure(_wifi);
    }
    expect(meter.levelFor(_wifi), NetworkQuality.poor);
    _add(meter, _fast, times: 20);
    expect(meter.levelFor(_wifi), NetworkQuality.excellent);
  });

  test('drops requests older than two minutes and falls back to the estimate', () {
    final clock = _Clock();
    final meter = _meter(clock);
    const estimated = DeviceConnection(type: DeviceConnectionType.wifi, downKbps: 20000);
    _add(meter, _slow, times: 3);
    expect(meter.levelFor(estimated), NetworkQuality.fair);
    clock.now = const Duration(minutes: 2, milliseconds: 1);
    expect(meter.levelFor(estimated), NetworkQuality.excellent);
  });

  testWidgets('tells when the oldest request ages out, without a new one', (tester) async {
    final clock = _Clock();
    var expired = 0;
    final meter = _meter(clock, onExpire: () => expired++);
    addTearDown(meter.dispose);
    _add(meter, _fast, times: 3);
    meter.levelFor(_wifi);
    await tester.pump(const Duration(minutes: 2));
    expect(expired, 0);
    await tester.pump(const Duration(milliseconds: 1));
    expect(expired, 1);
  });

  test('a median near a bound does not flap', () {
    final meter = _meter(_Clock(), config: const NetworkQualityConfig(window: 3));
    void at(int ms) => _add(meter, Duration(milliseconds: ms), times: 3);

    at(300);
    expect(meter.levelFor(_wifi), NetworkQuality.good);
    at(420); // past 400, but not by the margin
    expect(meter.levelFor(_wifi), NetworkQuality.good);
    at(500);
    expect(meter.levelFor(_wifi), NetworkQuality.fair);
    at(380); // back under 400, but not by the margin
    expect(meter.levelFor(_wifi), NetworkQuality.fair);
    at(330);
    expect(meter.levelFor(_wifi), NetworkQuality.good);
  });

  test('an estimate near a bound does not flap either', () {
    final meter = _meter(_Clock());
    DeviceConnection kbps(int value) => DeviceConnection(type: DeviceConnectionType.wifi, downKbps: value);
    expect(meter.levelFor(kbps(6000)), NetworkQuality.excellent);
    expect(meter.levelFor(kbps(4600)), NetworkQuality.excellent);
    expect(meter.levelFor(kbps(4000)), NetworkQuality.good);
    expect(meter.levelFor(kbps(5500)), NetworkQuality.good);
    expect(meter.levelFor(kbps(6100)), NetworkQuality.excellent);
  });

  test('the cellular generation counts only on cellular', () {
    const lte = DeviceConnection(type: DeviceConnectionType.cellular, generation: CellularGeneration.gen4);
    expect(_meter(_Clock()).levelFor(lte), NetworkQuality.good);
    expect(_meter(_Clock()).levelFor(lte.copyWith(generation: CellularGeneration.gen2)), NetworkQuality.poor);
    expect(_meter(_Clock()).levelFor(lte.copyWith(type: DeviceConnectionType.wifi)), NetworkQuality.unknown);
  });

  test('offline wins, and requests made while offline are ignored', () {
    final meter = _meter(_Clock());
    _add(meter, _fast, times: 3);
    expect(meter.levelFor(_offline), NetworkQuality.offline);
    _add(meter, _slow, times: 3, on: _offline);
    expect(meter.levelFor(_offline), NetworkQuality.offline);
    expect(meter.levelFor(_wifi), NetworkQuality.unknown);
  });

  test('a new network starts fresh, without the old one\'s requests or margin', () {
    final meter = _meter(_Clock());
    _add(meter, _slow, times: 3);
    expect(meter.levelFor(_wifi), NetworkQuality.fair);
    const lte = DeviceConnection(type: DeviceConnectionType.cellular, generation: CellularGeneration.gen5);
    expect(meter.levelFor(lte), NetworkQuality.excellent);
  });
}
