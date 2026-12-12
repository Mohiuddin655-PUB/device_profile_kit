# device_profile_kit

[![CI](https://github.com/Mohiuddin655-PUB/device_profile_kit/actions/workflows/ci.yml/badge.svg)](https://github.com/Mohiuddin655-PUB/device_profile_kit/actions/workflows/ci.yml)

Keeps a Flutter app smooth on every phone. It reads the device's capability natively,
sorts it into a `low`, `mid` or `high` tier, follows live conditions (heat, battery saver,
battery, network, accessibility, memory pressure, slow frames) and gives one snapshot that
says which animations, effects, media sizes, page sizes and caches to use.

Android and iOS. No dependencies besides Flutter. No personal data is read or sent. On web,
desktop or without the native side it quietly keeps mid-tier defaults.

## Start

```dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DeviceProfile.i.init(delegate: MyDelegate()); // a later call applies all its arguments
  PaintingBinding.instance.imageCache
    ..maximumSizeBytes = DeviceProfile.i.imageCacheBytes
    ..maximumSize = DeviceProfile.i.imageCacheCount;
  runApp(const MyApp());
}
```

A later `init` before `dispose` applies all its arguments (keys are added to the earlier ones), keeps live
drops and the override, tells listeners once and returns the first call's future.
Call `DeviceProfile.i.dispose()` to stop every listener; `init` may be called again later.

## Read

```dart
final profile = DeviceProfile.i;
profile.tier;                                   // DeviceTier.low / mid / high
profile.motion;                                 // MotionLevel.full / reduced / off
profile.allows(DeviceFeature.blur);
profile.pick(low: 12, mid: 24, high: 48);       // mid falls back to low when left out
profile.listCacheExtent;                        // ScrollCacheExtent.pixels(...) for lists
profile.specs;                                  // the raw DeviceSpecs (specs.isEmulator too)
profile.value.live;                             // DeviceLiveState: battery, connection, heat…
profile.value.toJson();                         // stable keys, for logs and debug screens
```

`DeviceProfile.i` is a `ValueListenable<DeviceProfileState>`, so you can listen to it. Listeners hear only
real changes: free RAM and disk drifting, or the battery moving inside a 5% step, don't wake them.
`DeviceProfile.i.memoryPressure` is a stream of every memory warning, for clearing your own caches.

## Signals

| Signal | In `specs` | Live | Android | iOS |
|---|---|---|---|---|
| RAM, cores, clock, disk, OS, model | yes | free disk and RAM on resume | yes | no clock |
| Thermal, battery saver | yes | yes | API 29+ thermal | yes |
| Reduce motion, animation scale | yes | yes | animator scale | Reduce Motion |
| Battery level (5% steps, floored), charging | `battery` | on demand | yes | -1 on simulator |
| Network type, metered, Data Saver | `connection` | on demand | ConnectivityManager | NWPathMonitor (Low Data Mode) |
| Link speed estimate | `connection.downKbps`, `.upKbps`, `.generation` | on demand | link bandwidth (kbps) | cellular generation (CoreTelephony) |
| Refresh rate, size, density | `display` | no | max mode | max FPS |
| Bold text, high contrast, font scale | `accessibility` | on demand | bold API 31+, contrast best effort | yes |
| Standby bucket | `standbyBucket` | no | API 28+ | 0 |
| Background restricted | `backgroundRestricted` | no | API 28+ | Background App Refresh off |

Memory pressure and jank drop the tier while they last. Android needs only
`ACCESS_NETWORK_STATE`, a normal permission with no prompt.

## What runs when

The kit only does work the app uses. A failed start of a signal group is tried again after 2 s,
10 s and 30 s, then on each resume.

- **Always, from `init`:** thermal, battery saver, reduce motion / animation scale and memory
  pressure, because the tier depends on them. Plus the frame timing for jank.
- **On demand, per group** (`DeviceSignalGroup.battery`, `.network`, `.accessibility`): the
  native listener starts the first time something needs it, and stays on for the session.
  - battery: a `DeviceRule` with `offOnLowBattery` (also the media preset's autoplay rule), a
    budget with `lowBatteryCut` above 0, or reading `live.battery`;
  - network: a `DeviceRule` with `offOnMetered`, `offOnDataSaver` or `offOnPoorNetwork`,
    `DeviceProfile.i.network` or `.media`, a budget with `dataSaverCut` or `poorNetworkCut` above 0,
    reading `live.connection` or `live.networkQuality`, or reporting a request;
  - accessibility: reading `live.accessibility`.
- **On first use:** the load budget (`DeviceProfile.i.budget`) and the motion watchdog.

A group that is not running still has values: the ones read at `init` and on each resume
refresh (battery and network), so they are a snapshot, not live. Code the kit can't see into,
such as a `DeviceRule.when` callback or your delegate, starts a group on its first read; to have
it live from the start, ask for it:

```dart
DeviceProfile.i.watch({DeviceSignalGroup.battery});
DeviceProfile.i.unwatch({DeviceSignalGroup.battery}); // takes back only your own watch
```

`dispose()` stops everything; a later `init` starts the same groups again.

## Rules

A `DeviceRule` says when something may run. Every condition is off until you name it:

```dart
const videoWallpaper = DeviceRule(minTier: DeviceTier.high, offOnPowerSave: true, offOnDataSaver: true);
DeviceProfile.i.check(videoWallpaper);

// Your own last check; a top-level function keeps the rule const.
bool cool(DeviceProfileState s) => s.live.thermal == DeviceThermal.normal;
const glow = DeviceRule(offOnLowBattery: true, lowBatteryLevel: 0.15, when: cool);
```

Conditions: `minTier`, `maxTier`, `offOnPowerSave`, `offWhenHot`, `offOnMetered`,
`offOnDataSaver`, `offOnPoorNetwork`, `offOnLowBattery` (with `lowBatteryLevel`, never while charging),
`offOnReduceMotion`, `offOnLowStorage`, `when`.

Replace the default rule of any `DeviceFeature`:

```dart
DeviceProfile.i.init(featureRules: {DeviceFeature.blur: DeviceRule(minTier: DeviceTier.high, offWhenHot: true)});
```

## Values and keys

`DeviceValue` gives a value per tier. A `DeviceKey` names a typed setting with its default,
which the app can replace by name, such as from remote config:

```dart
const pageSize = DeviceKey<int>('page_size', DeviceValue(low: 20, mid: 40, high: 80));
const wallpaperVideo = DeviceKey<bool>('chat_wallpaper_video', DeviceRule(minTier: DeviceTier.high));

DeviceProfile.i.valueOf(pageSize);      // int
DeviceProfile.i.check(wallpaperVideo);  // bool

DeviceProfile.i.init(keys: {'page_size': DeviceValue(low: 10, high: 40)});
DeviceProfile.i.setKeys({'chat_wallpaper_video': DeviceRule(minTier: DeviceTier.mid)}); // later; listeners are told
```

A replacement that gives the wrong type is ignored (and asserts in debug). Rules, values,
keys and presets all implement `DeviceResolver<T>`; implement it for your own answers.

## Presets

Plain const objects; copy and change any field.

```dart
DeviceProfile.i.media.videoMaxHeight;   // MediaBudget
DeviceProfile.i.network.pageSize;       // NetworkBudget

DeviceProfile.i.init(
  media: MediaPreset(low: MediaPreset.lowBudget.copyWith(prefetchCount: 0)),
  network: const NetworkPreset(prefetchOnMetered: false),
);
```

| Preset field | low | mid | high | Cut back when |
|---|---|---|---|---|
| `media.autoplayVideo` | off | on | on | battery saver, hot, Data Saver, battery < 20%, poor network |
| `media.videoMaxHeight` | 480 | 720 | 1080 | metered: 720; Data Saver or battery saver: 480 |
| `media.imageScale` (decode size) | 0.5 | 0.75 | 1 | |
| `media.prefetchCount` | 1 | 3 | 5 | Data Saver or battery saver: 1 |
| `network.pageSize` | 15 | 30 | 50 | |
| `network.imageScale` (download size) | 0.5 | 0.75 | 1 | Data Saver or poor network: 0.5 |
| `network.prefetch` | off | on | on | offline, Data Saver, poor network; metered if `prefetchOnMetered` is false |
| blur | off | on | on | |
| backdrop blur (`DeviceFeature.backdropBlur`) | follows blur | follows blur | follows blur | its own feature rule, or a feature rule turning blur off |
| shaders | off | off | on | |
| particles | off | on | on | battery saver |
| image cache | 50 MB / 300 | 100 MB / 600 | 200 MB / 1000 | |
| disk cache | 100 MB | 250 MB | 500 MB | low storage: 50 MB |
| `listCacheExtent` | 250 | 500 | 1000 | |

`media` follows the live tier, so heat or jank can change `media.imageScale` mid-session. For cache keys and
decode widths (`ResizeImage`, `cacheWidth`) use `DeviceProfile.i.sessionMedia`: the base tier's budget, fixed
from the first snapshot after `init`, so a tier drop never decodes every image again under new keys.
`media.autoplayVideo` is the answer for players: it needs `allows(DeviceFeature.autoplayVideo)` (battery saver,
your feature rules) and the media preset's `autoplayRule` (heat, Data Saver, low battery, poor network).

`DeviceFeature.blur` gates blur as before: off on low. A cheap static blur, such as a pre-blurred asset or a
glow drawn once, needs no gate. `DeviceFeature.backdropBlur` is a separate switch for `BackdropFilter`, which
blurs again every frame. By default it follows `blur`, and you can turn it off on its own:
`init(featureRules: {DeviceFeature.backdropBlur: DeviceRule(minTier: DeviceTier.high)})`.
`DeviceProfile.i.blurSigma(20)` sizes a sigma by tier (low ×0.5, mid ×0.75, high ×1) and gives 0 while blur
is off, when the filter is best left out.

## Network quality

`DeviceProfile.i.networkQuality` (also `state.live.networkQuality`) is `unknown`, `offline`, `poor`, `fair`,
`good` or `excellent`. It comes from the app's own requests when there are at least 3 in the last 2 minutes
(the last 20 are kept), else from the system's estimate: Android's link bandwidth, or on iOS the cellular
generation while on cellular (2G poor, 3G fair, 4G good, 5G excellent). With neither it is `unknown`. No new
permissions. Nothing runs until the app reads it or reports a request.

Report each request from the one place the app makes them, such as its HTTP wrapper:

```dart
Future<Response> send(Request request) async {
  final watch = Stopwatch()..start();
  try {
    final response = await client.send(request).timeout(const Duration(seconds: 15));
    final bytes = await response.stream.toBytes();
    DeviceProfile.i.reportNetworkSample(latency: watch.elapsed, bytes: bytes.length);
    return Response.bytes(bytes, response.statusCode);
  } on TimeoutException {
    DeviceProfile.i.reportNetworkFailure(); // counts as endlessly slow
    rethrow;
  } on SocketException {
    DeviceProfile.i.reportNetworkFailure();
    rethrow;
  }
}
```

`latency` is until the answer; for a download, pass `transfer` too (the time its body took) to measure speed
apart from the wait. Report only failures of the network (timeouts, no connection), not a server's 4xx or 5xx
answer, which is a sample. Requests made while offline are ignored, and a switch to another network starts
afresh.

The level is the worse of the median latency and the median speed (speed counts once 2 responses of at least
16 KB are in):

| Level | Median latency | Median speed |
|---|---|---|
| `excellent` | ≤ 150 ms | ≥ 5000 kbps |
| `good` | ≤ 400 ms | ≥ 1000 kbps |
| `fair` | ≤ 1200 ms | ≥ 150 kbps |
| `poor` | above | below |

A median must cross a bound by 20% (`margin`) to change the level, so it doesn't flap. Listeners hear only when
the level changes, never per request. Change any of it with `init(networkQuality: NetworkQualityConfig(...))`.

On `poor`: `network.prefetch` off and `network.imageScale` at most 0.5 (`prefetchOnPoorNetwork`,
`poorNetworkImageScale`), `media.autoplayVideo` off (`autoplayOnPoorNetwork`), `DeviceRule(offOnPoorNetwork:
true)` off, and the budget takes `poorNetworkCut` points off (0 by default). See it on a fast phone with
`DeviceProfile.i.override(networkQuality: NetworkQuality.poor)`.

## Widgets

Each rebuilds only when its own answer changes, so a battery step or a network switch
doesn't rebuild what it doesn't touch.

```dart
DeviceFeatureGate(feature: DeviceFeature.blur, fallback: const ColoredBox(color: Colors.black54), child: blurred);
DeviceRuleGate(rule: wallpaperVideo, fallback: stillWallpaper, child: videoWallpaper);
DeviceProfileBuilder(select: (s) => s.tier, builder: (context, state) => Text(state.tier.name));
DeviceProfileSelector<int>(select: (s) => s.valueOf(pageSize), builder: (context, size, _) => Feed(pageSize: size));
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

Animations off or reduce motion on the phone makes every class still. Battery saver (and the low tier's
reduced motion) stops decorative and ambient motion and cuts heavy motion back. A hot phone doesn't stop
motion by itself: heat drops the tier, and each class then gets that tier's mode.

```dart
MotionGate(kind: MotionClass.ambient, still: const BackgroundStill(), child: const BackgroundWaves());

final waves = MotionController(kind: MotionClass.decorative, vsync: this, duration: const Duration(seconds: 4));
waves.loop(reverse: true); // rests on its end while still, starts again by itself when allowed

MotionBuilder(kind: MotionClass.heavy, builder: (context, mode) => Confetti(count: mode == MotionMode.full ? 120 : 40));

DeviceProfile.i.motionDurationFor(MotionClass.essential, const Duration(milliseconds: 300));

final dots = MotionController(kind: MotionClass.feedback, vsync: this, duration: const Duration(milliseconds: 900));
dots.loop(delay: const Duration(milliseconds: 150)); // a reduced loop keeps its period and repaints at 30 fps
card.play(delay: const Duration(milliseconds: 80) * index); // staggers shrink while reduced and vanish while still
waves.modeListenable; // hears device, watchdog and budget changes

// Motion driven from a tick callback: a timeline, a voice wave, a background clock.
final clock = createMotionTicker(this, MotionClass.ambient, (elapsed) => _paint(elapsed), label: 'home_clock')..start();
clock.dispose();
```

`MotionController.repeat()` goes the way of `loop()`. While still, a controller keeps its real duration and
rests on its still frame, so `repeat` never runs on a zero period. A `MotionTicker` stops while still, ticks
at most `reducedFps` times a second while reduced, starts again by itself, and is watched by the watchdog;
the elapsed time it passes counts only the time it ran.

Change the table with `DeviceProfile.i.init(motionRules: MotionRules(low: {...}))`.

## Testing other devices

See a low-end, hot or saving device on a strong phone; every listener and widget follows:

```dart
DeviceProfile.i.override(tier: DeviceTier.low);
DeviceProfile.i.override(thermal: DeviceThermal.hot, dataSaver: true, batteryLevel: 0.1);
DeviceProfile.i.override(networkQuality: NetworkQuality.poor);
DeviceProfile.i.clearOverride();
```

Fields left null keep the real value; an overridden tier is exact (live drops don't move it).

### Per-animation watchdog

Every `MotionController` of a watched class (decorative, ambient and heavy by default) is judged on
its own: if frames turn slow while it runs, and slower than when it doesn't run, only that animation
is cut back, full to reduced, then to still. A frame counts for an animation only if it ran through the
whole frame. With enough frames where it ran alone, it is judged on those; otherwise it is blamed only if
frames were slow with it and not without it. Animations that always run together lose the heaviest kind
first (heavy, ambient, decorative), the latest started on a tie. It tries one step more after `recoverAfter`, waiting twice
as long each time it is cut again. On only in profile and release builds by default.

```dart
await DeviceProfile.i.init(
  motionWatchdog: const MotionWatchdogConfig(slowFrameRatio: 0.3, recoverAfter: Duration(minutes: 2)),
);
MotionController(kind: MotionClass.heavy, vsync: this, duration: d, debugLabel: 'reward_confetti'); // watched
MotionController(kind: MotionClass.heavy, vsync: this, duration: d, watch: false);                  // not watched
MotionWatchdog.i.report; // {'reward_confetti': 'reduced'}
```

Animations that share a label (`debugLabel`, or `label` on an attachment or ticker) are judged and cut as one,
so identical tiles are cut together. The cut outlives them for the session: a screen opened again starts at
it, and its wait to try again starts over then. An animation with no label (its label is just its class
name) is judged on its own.

`DeviceProfileDelegate.onMotionCapped(label, kind, cap)` tells the app, for logs and crash keys.

### Implicit animations and existing controllers

```dart
AnimatedContainer(
  duration: AppDurations.medium.motion(MotionClass.essential), // zero while still, half while reduced: one-off runs only
  curve: Curves.elasticOut.motion(MotionClass.essential),      // calm curve while reduced
);
AnimationController(vsync: this, duration: period.motionLoop(MotionClass.ambient))..repeat(); // never zero; keeps its period
Future.delayed(stagger.motionDelay(MotionClass.essential), show);                             // zero while still

// An AnimationController you already have, without rewriting it as a MotionController.
final attachment = controller.attachMotion(MotionClass.heavy, repeats: true, onResume: () => controller.repeat());
Lottie(controller: attachment.view); // repaints at 30 fps while reduced
controller.motionView(MotionClass.heavy); // the same cap without an attachment
attachment.detach(); // before controller.dispose()
```

Curves cost nothing to draw; only springy ones (elastic, bounce, back) are swapped for a calm one while
reduced, because squeezed into a shorter run they look like a jolt. `Duration.motion`, `motionLoop`,
`motionDelay` and `Curve.motion` read the profile when called: call them in `build` under something that
rebuilds on profile changes (`MotionBuilder`, `DeviceProfileSelector`). Never pass `motion()` to `repeat()`:
it is zero while still. An attached controller gets sized durations (loops keep their period with
`repeats: true`), rests on its still frame and is watched by the watchdog. A plain controller can't cap its
own frames, so hand `attachment.view` (or `controller.motionView(kind)`) to the widget that repaints on it.

## Load budget (percent)

You don't need to know what is normal on each phone. Give each heavy feature its **share**, the percent
of the strongest phone it uses while it runs, and its **priority** (0..100). Each tier carries a percent
of the strongest phone (low 40, mid 70, high 100). Battery saver, a low battery, data saver and a poor
network take points off, and heat and memory pressure lower the tier. When the running features add up to more than
that, the lowest priority ones run reduced (half their share by default), then are skipped. They come
back as soon as there is room. Priority 100 is never cut.

Groups limit how many of one kind run at once, whatever their share: by default 1/2/4 videos and 2/4/8
sounds by tier. A hot phone is on a lower tier, so it plays fewer at once.

```dart
await DeviceProfile.i.init(
  budget: const DeviceBudgetPreset(loads: {
    'video_call': DeviceLoad(share: 40, priority: 100),
    'wallpaper_video': DeviceLoad(share: 30, priority: 30, group: DeviceGroups.video),
    'feed_video': DeviceLoad(share: 10, priority: 60, group: DeviceGroups.video),
    'voice_note': DeviceLoad(share: 5, priority: 80, group: DeviceGroups.audio),
    'confetti': DeviceLoad(share: 20, priority: 10, reducedShare: 8),
  }),
);

// A widget holds its room while seen: not under another route, not offstage.
DeviceBudgetGate(feature: 'wallpaper_video', child: videoBg, skipped: imageBg);

// A player holds it while playing.
final slot = DeviceProfile.i.budget.acquire('feed_video');
slot.addListener(() => slot.value == DeviceLoadMode.skipped ? player.pause() : player.play());
slot.release(); // when it stops

// An animation holds it only while it runs.
MotionController(kind: MotionClass.heavy, vsync: this, duration: d, budget: 'confetti')..play();

DeviceProfile.i.budget.wouldRun('confetti'); // ask before starting
DeviceProfile.i.budget.report;               // {video_call: full, confetti: skipped}
```

`slot.value`, `wouldRun` and `report` are current at once; listeners hear of a change once per frame,
outside build, layout and paint, so taking a slot while building never rebuilds a sibling mid-frame.

A load may be in several groups: `DeviceLoad(share: 10, priority: 60, groups: {DeviceGroups.video, DeviceGroups.audio})`
counts against each limit and is skipped when any is full (`group:` still works for one). `wouldRun` ranks the
feature as `acquire` would (pass `latest: false` for an item that only joins). A feature in no preset and with
no `load` asserts in debug.

| | low | mid | high |
|---|---|---|---|
| Capacity | 40% | 70% | 100% |
| Videos at once | 1 | 2 | 4 |
| Sounds at once | 2 | 4 | 8 |

### Lists and grids

`DeviceBudgetItem` takes room only while truly seen: inside every scroll view around it, on the current route
and not in an offstage subtree (a hidden tab, a covered page); its priority follows how much of it shows and how near
the middle it is. The latest one picked in a group (a tap, or `acquire` with `latest: true`) always plays
first, below only priority 100. With `rotate`, members left out take turns, so every item plays for a while.
It also measures again when its layout moves without a scroll (an item inserted above, a growing header, the
keyboard, the end of a route transition), heard through the nearest `ScrollNotificationObserver` (every
`Scaffold` has one).

```dart
const DeviceBudgetPreset(loads: {
  'feed_video': DeviceLoad(share: 5, priority: 50, group: DeviceGroups.video, rotate: Duration(seconds: 8)),
});

GridView.builder(
  itemBuilder: (context, i) => DeviceBudgetItem(
    feature: 'feed_video',
    builder: (context, mode, pick) => GestureDetector(
      onTap: pick, // this one plays first now
      child: mode == DeviceLoadMode.skipped ? Thumbnail(i) : VideoTile(i),
    ),
  ),
);

slot.update(priority: 80); // change a running slot's priority or share
slot.bump();               // make it the latest of its group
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

  @override
  void onMemoryPressure() => myCaches.clear(); // every warning, even after the tier drops are used up
}
```

After remote config loads, call `DeviceProfile.i.refreshForcedTier()`.

## Tuning

`init` takes `DeviceTierRules` (tier thresholds), `DeviceProfilePolicy` (what each tier may use,
via `DeviceTierLimits`, plus thermal and storage rules), `JankConfig`, `MotionRules`,
`MediaPreset`, `NetworkPreset`, `NetworkQualityConfig`, `featureRules`, `keys`, `specsTimeout`,
`maxMemoryDrops`, `memoryRecovery` and `refreshEvery`.

Live rules by default: hot drops one tier, critical two; battery saver keeps motion at most
reduced and stops particles and autoplay; reduce motion or a zero animation scale turns motion
off; memory pressure drops one tier and steps back up after 5 minutes without it. Jank is
watched in profile and release builds after a 5 s warm-up, only while the app is in front. A
frame is slow past max(frame budget × `slowFrameFactor`, `minSlowFrame`): 16.7 ms by default, so
a healthy 90/120 Hz phone is never flagged. Steady slow frames drop a tier (at most `maxDrops`, 2,
in force at once, 30 s apart) and 10 smooth windows in a row step it back up; a later slump can
drop again. Free disk, RAM, battery and network are read again on resume
at most once a minute, or with `DeviceProfile.i.refreshSpecs()`. If the first read fails or is
slow, it is retried after 2 s, 10 s and 30 s, then on each resume, and the tier is sorted again.

## Versioning

From 1.0.0 the kit follows semantic versioning: a minor version adds, a major version breaks. Renamed APIs keep
their old name, marked `@Deprecated`, until the next major version. `DeviceProfileReason` may get new values in
a minor version, so give an exhaustive `switch` on it a default branch.
