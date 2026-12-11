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

## Animations

Give each animation a `MotionClass` by what it is for; the tier, battery saver, heat and the
phone's motion setting then decide its `MotionMode` (`still`, `reduced` or `full`):

| Class | For | low | mid | high |
|---|---|---|---|---|
| `essential` | page, sheet, tab changes | reduced (shorter) | full | full |
| `feedback` | press, ripple, toggle | full | full | full |
| `decorative` | looks only | still | full | full |
| `ambient` | loops on its own | still | reduced (30 fps) | full |
| `heavy` | blur, shaders, particles, Lottie | still | reduced (30 fps) | full |

Animations off or reduce motion on the phone makes every class still. Battery saver or a hot phone
stops decorative and ambient motion and cuts heavy motion back.

```dart
// Swap the animated widget for its still look.
MotionGate(kind: MotionClass.ambient, still: const BackgroundStill(), child: const BackgroundWaves());

// Drive your own animation: play / loop instead of forward / repeat.
final waves = MotionController(kind: MotionClass.decorative, vsync: this, duration: const Duration(seconds: 4));
waves.loop(reverse: true); // rests on its end while still, starts again by itself when allowed

// Build per mode, such as fewer particles when reduced.
MotionBuilder(kind: MotionClass.heavy, builder: (context, mode) => Confetti(count: mode == MotionMode.full ? 120 : 40));

// Durations for implicit animations.
DeviceProfile.i.motionDurationFor(MotionClass.essential, const Duration(milliseconds: 300));
```

Change the table with `DeviceProfile.i.init(motionRules: MotionRules(low: {...}))`.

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
