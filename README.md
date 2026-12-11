# device_profile_kit

Keeps a Flutter app smooth on every phone. It reads the device's capability natively,
sorts it into a `low`, `mid` or `high` tier, follows live conditions (heat, battery saver,
reduce motion, memory pressure, slow frames) and gives one snapshot that says which
animations, heavy effects, video autoplay and cache sizes to use.

Android and iOS. No dependencies besides Flutter. No personal data is read or sent.

## Start

```dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DeviceProfile.i.init(delegate: MyDelegate()); // safe to call more than once
  PaintingBinding.instance.imageCache
    ..maximumSizeBytes = DeviceProfile.i.imageCacheBytes
    ..maximumSize = DeviceProfile.i.imageCacheCount;
  runApp(const MyApp());
}
```

Call `DeviceProfile.i.dispose()` to stop every listener; `init` may be called again later.

## Read

```dart
final profile = DeviceProfile.i;
profile.tier;                                       // DeviceTier.low / mid / high
profile.motion;                                     // MotionLevel.full / reduced / off
profile.allows(DeviceFeature.blur);
profile.motionDuration(const Duration(milliseconds: 300)); // zero when motion is off
profile.listCacheExtent;  // ScrollCacheExtent.pixels(...) for lists
profile.diskCacheBytes;                             // for your disk image cache
profile.specs;                                      // the raw DeviceSpecs
```

`DeviceProfile.i` is a `ValueListenable<DeviceProfileState>`, so you can listen to it,
or use the widgets:

```dart
DeviceProfileBuilder(builder: (context, state) => Text(state.tier.name));

DeviceFeatureGate(
  feature: DeviceFeature.blur,
  fallback: const ColoredBox(color: Colors.black54),
  child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8), child: const SizedBox.expand()),
);
```

## Delegate

The kit uses no packages, so anything that needs one goes through your delegate:

```dart
class MyDelegate extends DeviceProfileDelegate {
  @override
  DeviceTier? forcedTier(DeviceSpecs specs) => remoteConfigTierFor(specs.model);

  @override
  void onProfileChanged(DeviceProfileState state, DeviceProfileReason reason) =>
      crashKeys.set('device_tier', state.tier.name);

  @override
  void onError(String code, Object error, StackTrace stack) => recordNonFatal(code, error, stack);
}
```

After remote config loads, call `DeviceProfile.i.refreshForcedTier()`.

## Tuning

`init` takes `DeviceTierRules` (tier thresholds), `DeviceProfilePolicy` (what each tier
may use, via `DeviceTierBudget`, plus thermal and storage rules), `JankConfig` (frame
windows, slow-frame share, cooldown, max drops) and `specsTimeout`.

Live rules by default: hot drops one tier, critical two; battery saver keeps motion at most
reduced and stops particles and autoplay; reduce motion or a zero animation scale turns
motion off; memory pressure drops one tier for the rest of the session; steady jank drops a
tier, at most twice per session with a 30 s cooldown.
