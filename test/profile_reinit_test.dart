import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'engine_fakes.dart';
import 'support/kit_harness.dart';

DeviceProfile get profile => DeviceProfile.i;

bool highOnly(DeviceProfileState state) => state.tier == DeviceTier.high;

void main() {
  setUp(startKit);
  tearDown(stopKit);

  group('a second init', () {
    test('applies every argument and tells listeners once', () async {
      var told = 0;
      void count() => told++;
      profile.addListener(count);
      addTearDown(() => profile.removeListener(count));
      final delegate = RecordingDelegate()..forced = (_) => DeviceTier.high;
      await profile.init(
        delegate: delegate,
        policy: const DeviceProfilePolicy(high: DeviceTierLimits.mid),
        featureRules: const {DeviceFeature.particles: DeviceRule(minTier: DeviceTier.high, maxTier: DeviceTier.mid)},
        media: const MediaPreset(high: MediaPreset.lowBudget),
        keys: const {'page': DeviceValue(low: 1, high: 2)},
      );
      expect(told, 1);
      // The new delegate's forced tier, under the new policy and feature rules.
      expect(profile.tier, DeviceTier.high);
      expect(profile.listCacheExtent, DeviceTierLimits.mid.listCacheExtent);
      expect(profile.allows(DeviceFeature.particles), isFalse);
      expect(profile.media.videoMaxHeight, MediaPreset.lowBudget.videoMaxHeight);
      expect(profile.keyResolver('page'), isNotNull);
      expect(delegate.changes, [DeviceProfileReason.initial]);
      expect(profile.isInitialized, isTrue);
    });

    test('with nothing new still tells listeners once, as presets may have changed', () async {
      var told = 0;
      void count() => told++;
      profile.addListener(count);
      addTearDown(() => profile.removeListener(count));
      await profile.init(network: const NetworkPreset(prefetchOnMetered: false));
      expect(told, 1);
    });

    test('drops a feature rule the earlier call gave', () async {
      await profile.init(featureRules: const {DeviceFeature.particles: DeviceRule(when: highOnly)});
      expect(profile.allows(DeviceFeature.particles), isFalse);
      await profile.init();
      expect(profile.allows(DeviceFeature.particles), isTrue);
    });

    test('keeps the test override', () async {
      profile.override(tier: DeviceTier.low);
      await profile.init();
      expect(profile.tier, DeviceTier.low);
    });
  });

  test('sessionMedia keeps the base tier\'s values while the live tier drops', () {
    expect(profile.sessionMedia, MediaPreset.midBudget);
    profile.override(thermal: DeviceThermal.critical);
    expect(profile.tier, DeviceTier.low);
    expect(profile.media.imageScale, MediaPreset.lowBudget.imageScale);
    expect(profile.sessionMedia.imageScale, MediaPreset.midBudget.imageScale);
  });

  group('blur', () {
    test('blur is as in 1.3.0, off on low only, and backdrop blur follows it by default', () {
      for (final (tier, on) in [(DeviceTier.low, false), (DeviceTier.mid, true), (DeviceTier.high, true)]) {
        final state = stateOf(tier);
        expect([state.allows(DeviceFeature.blur), state.allows(DeviceFeature.backdropBlur)], [on, on], reason: tier.name);
      }
    });

    test('backdrop blur can be turned off on its own', () async {
      await profile.init(featureRules: const {DeviceFeature.backdropBlur: DeviceRule(minTier: DeviceTier.high)});
      expect([profile.allows(DeviceFeature.blur), profile.allows(DeviceFeature.backdropBlur)], [true, false]);
    });

    test('limits that leave backdrop blur out follow blur, as before the split', () {
      const off = DeviceTierLimits(
        motion: MotionLevel.full,
        blur: false,
        shaders: false,
        particles: false,
        autoplayVideo: false,
        decorativeMotion: false,
        imageCacheBytes: 1,
        imageCacheCount: 1,
        diskCacheBytes: 1,
        listCacheExtent: 1,
      );
      final state = const DeviceProfilePolicy(mid: off).resolve(specs: const DeviceSpecs(), baseTier: DeviceTier.mid, live: const DeviceLiveState());
      expect([state.blur, state.backdropBlur], [false, false]);
    });

    test('a feature rule that turns blur off turns backdrop blur off too, unless backdrop has its own', () async {
      await profile.init(featureRules: const {DeviceFeature.blur: DeviceRule(minTier: DeviceTier.high)});
      expect([profile.allows(DeviceFeature.blur), profile.allows(DeviceFeature.backdropBlur)], [false, false]);
      await profile.init(
        featureRules: const {
          DeviceFeature.blur: DeviceRule(minTier: DeviceTier.high),
          DeviceFeature.backdropBlur: DeviceRule(),
        },
      );
      expect([profile.allows(DeviceFeature.blur), profile.allows(DeviceFeature.backdropBlur)], [false, true]);
    });

    test('blurSigma scales by tier and is 0 while blur is off', () async {
      expect(profile.blurSigma(20), 15);
      // Blur is off on low, so the filter is best left out there.
      profile.override(tier: DeviceTier.low);
      expect(profile.blurSigma(20), 0);
      profile.override(tier: DeviceTier.high);
      expect(profile.blurSigma(20), 20);
      profile.clearOverride();
      await profile.init(featureRules: const {DeviceFeature.blur: DeviceRule(minTier: DeviceTier.high)});
      expect(profile.blurSigma(20), 0);
    });
  });

  test('media.autoplayVideo also follows the policy flag and its feature rule', () async {
    expect([profile.media.autoplayVideo, profile.allows(DeviceFeature.autoplayVideo)], [true, true]);
    await profile.init(featureRules: const {DeviceFeature.autoplayVideo: DeviceRule(minTier: DeviceTier.high)});
    expect([profile.media.autoplayVideo, profile.allows(DeviceFeature.autoplayVideo)], [false, false]);
  });

  test('DeviceGroups are keys, exported as before', () {
    expect([DeviceGroups.video, DeviceGroups.audio], ['video', 'audio']);
  });
}
