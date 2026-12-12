import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/kit_harness.dart';

const int _mb = 1024 * 1024;
const int _gb = 1024 * _mb;

void main() {
  test('each tier gets its own budget', () {
    final low = stateOf(DeviceTier.low);
    expect([low.motion, low.blur, low.backdropBlur, low.shaders, low.particles, low.autoplayVideo], [MotionLevel.reduced, false, false, false, false, false]);
    expect([low.imageCacheBytes, low.imageCacheCount, low.diskCacheBytes], [50 * _mb, 300, 100 * _mb]);
    expect(low.listCacheExtent, 250);

    final mid = stateOf(DeviceTier.mid);
    expect([mid.motion, mid.blur, mid.backdropBlur, mid.shaders, mid.particles, mid.autoplayVideo], [MotionLevel.full, true, true, false, true, true]);
    expect([mid.imageCacheBytes, mid.imageCacheCount, mid.diskCacheBytes], [100 * _mb, 600, 250 * _mb]);

    final high = stateOf(DeviceTier.high);
    expect([high.motion, high.blur, high.backdropBlur, high.shaders, high.particles], [MotionLevel.full, true, true, true, true]);
    expect([high.imageCacheBytes, high.imageCacheCount, high.diskCacheBytes], [200 * _mb, 1000, 500 * _mb]);
    expect(high.listCacheExtent, 1000);
  });

  group('thermal', () {
    test('warm keeps the tier, hot drops one step and critical two', () {
      expect(stateOf(DeviceTier.high, live: const DeviceLiveState(thermal: DeviceThermal.warm)).tier, DeviceTier.high);
      expect(stateOf(DeviceTier.high, live: const DeviceLiveState(thermal: DeviceThermal.hot)).tier, DeviceTier.mid);
      expect(stateOf(DeviceTier.high, live: const DeviceLiveState(thermal: DeviceThermal.critical)).tier, DeviceTier.low);
    });

    test('drops never go below low, and the base tier is kept', () {
      final state = stateOf(DeviceTier.mid, live: const DeviceLiveState(thermal: DeviceThermal.critical));
      expect(state.tier, DeviceTier.low);
      expect(state.baseTier, DeviceTier.mid);
    });
  });

  group('power save', () {
    test('motion is at most reduced and particles and autoplay stop', () {
      final state = stateOf(DeviceTier.high, live: const DeviceLiveState(powerSave: true));
      expect(state.tier, DeviceTier.high);
      expect(state.motion, MotionLevel.reduced);
      expect(state.particles, isFalse);
      expect(state.autoplayVideo, isFalse);
      expect(state.decorativeMotion, isFalse);
      expect(state.blur, isTrue);
    });

    test('a low tier stays at reduced motion, never raised', () {
      expect(stateOf(DeviceTier.low, live: const DeviceLiveState(powerSave: true)).motion, MotionLevel.reduced);
    });
  });

  test('reduce motion or an animation scale of 0 turns motion off', () {
    expect(stateOf(DeviceTier.high, live: const DeviceLiveState(reduceMotion: true)).motion, MotionLevel.off);
    expect(stateOf(DeviceTier.high, live: const DeviceLiveState(animationScale: 0)).motion, MotionLevel.off);
    expect(stateOf(DeviceTier.high, live: const DeviceLiveState(animationScale: 0.5)).motion, MotionLevel.full);
  });

  group('storage', () {
    test('low free space shrinks the disk cache to 50 MB', () {
      final state = stateOf(
        DeviceTier.high,
        specs: const DeviceSpecs(totalDiskBytes: 64 * _gb, freeDiskBytes: _gb),
      );
      expect(state.lowStorage, isTrue);
      expect(state.diskCacheBytes, 50 * _mb);
    });

    test('a free share under 5% of the disk counts as low too', () {
      const policy = DeviceProfilePolicy(lowStorageFreeBytes: 0);
      const specs = DeviceSpecs(totalDiskBytes: 512 * _gb, freeDiskBytes: 20 * _gb);
      final state = policy.resolve(specs: specs, baseTier: DeviceTier.mid, live: const DeviceLiveState());
      expect(state.lowStorage, isTrue);
      expect(state.diskCacheBytes, 50 * _mb);
    });

    test('plenty of space keeps the tier cache', () {
      final state = stateOf(
        DeviceTier.high,
        specs: const DeviceSpecs(totalDiskBytes: 64 * _gb, freeDiskBytes: 20 * _gb),
      );
      expect(state.lowStorage, isFalse);
      expect(state.diskCacheBytes, 500 * _mb);
    });

    test('an unknown disk size is not low storage', () {
      final state = stateOf(DeviceTier.high, specs: const DeviceSpecs(totalDiskBytes: 0, freeDiskBytes: 0));
      expect(state.lowStorage, isFalse);
      expect(state.diskCacheBytes, 500 * _mb);
    });
  });

  test('memory and jank drops each lower the tier one step', () {
    expect(stateOf(DeviceTier.high, live: const DeviceLiveState(memoryDrops: 1)).tier, DeviceTier.mid);
    expect(stateOf(DeviceTier.high, live: const DeviceLiveState(jankDrops: 1)).tier, DeviceTier.mid);
    expect(stateOf(DeviceTier.high, live: const DeviceLiveState(memoryDrops: 1, jankDrops: 1)).tier, DeviceTier.low);
    expect(stateOf(DeviceTier.mid, live: const DeviceLiveState(memoryDrops: 1, jankDrops: 2, thermal: DeviceThermal.hot)).tier, DeviceTier.low);
  });
}
