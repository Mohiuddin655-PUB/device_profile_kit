## 1.4.1

* Dart 3.12 minimum, so Flutter 3.44 (the stated minimum) can resolve the package.

## 1.4.0

* Fix: a `MotionController`, an attached controller or a `motionLoop` duration is never zero while still, so
  `repeat()` no longer asserts (debug) or throws (release); it rests on its still frame. `MotionController.repeat`
  goes the way of `loop()`. Never pass `Duration.motion` to `repeat()`; use `Duration.motionLoop`.
* Fix: a looping `MotionController` holds its budget room only while it may move.
* Fix: reduced loops (spinners, typing dots) keep their period and repaint at `reducedFps`.
* Fix: `DeviceBudget.wouldRun` ranks the feature as `acquire` would; new `latest:` argument.
* `MotionTicker` / `createMotionTicker` for ticker-driven motion: stops while still, throttled while reduced,
  watched by the watchdog.
* `modeListenable` on `MotionController`, `MotionAttachment` and `MotionTicker`, watchdog cuts included.
* `Duration.motionDelay`, `Duration.motionLoop`, `MotionController.play(delay:)` and `loop(delay:)`.
* Frame-capped views for controllers the app keeps: `MotionAttachment.view`, `Animation<double>.motionView(kind)`;
  `attachMotion(repeats:)`.
* Watchdog: caps and records are kept per label for the session, so identical tiles are cut together and a
  reopened screen starts at its cut; partner work per frame is bounded. `onMotionCapped` gets the label group.
* `DeviceLoad(groups: {...})`: a load in several groups counts against each limit. `DeviceGroups` moved to
  `lib/keys` (same import).
* `DeviceProfile.i.sessionMedia`: a session-stable media budget for cache keys and decode widths.
* `DeviceFeature.backdropBlur`: a separate switch for `BackdropFilter`. It follows `DeviceFeature.blur` by
  default, so nothing changes until a rule turns it off on its own. `DeviceProfile.i.blurSigma(sigma)`.
  An exhaustive `switch` on `DeviceFeature` needs the new value.
* `media.autoplayVideo` also follows `allows(DeviceFeature.autoplayVideo)`.
* A second `init` applies every argument and notifies once.
* `DeviceBudgetGate` releases its room under another route or offstage; `DeviceBudgetItem` measures again on
  layout changes without a scroll.
* A failed signal-group start is retried after 2/10/30 s and on resume.
* An unknown budget feature with no load asserts in debug.
* Battery level is floored to its 5% step natively. Android: a lost network that is no longer the default no
  longer reports offline. A debugLabel containing "; DISPOSED" no longer confuses `attachMotion`.
* Docs: heat only drops the tier; `Duration.motion` and `Curve.motion` need a rebuild on profile changes.
* CI also checks Flutter 3.44.0, the minimum.

## 1.3.0

* Network quality: `DeviceProfile.i.networkQuality` (`state.live.networkQuality`) is `unknown`, `offline`,
  `poor`, `fair`, `good` or `excellent`. The app reports its own requests with
  `DeviceProfile.i.reportNetworkSample(latency:, bytes:, transfer:)` and `reportNetworkFailure()`; at least 3 in
  the last 2 minutes win (medians of the last 20), else the system's estimate counts: Android's link bandwidth
  (`DeviceConnection.downKbps`, `.upKbps`), iOS's cellular generation while on cellular
  (`DeviceConnection.generation`, CoreTelephony). No new permissions. Thresholds and window in
  `init(networkQuality: NetworkQualityConfig(...))`; a 20% margin keeps the level from flapping, and listeners
  hear only level changes (`DeviceProfileReason.networkQuality`), never single requests or estimate moves.
  Nothing runs until the app reads it or reports a request.
* On a poor network: `NetworkPreset` stops prefetch and caps the image scale at 0.5 (`prefetchOnPoorNetwork`,
  `poorNetworkImageScale`), `MediaPreset` turns autoplay off (`autoplayOnPoorNetwork`),
  `DeviceRule(offOnPoorNetwork: true)` is off, and `DeviceBudgetPreset.poorNetworkCut` takes points off (0 by
  default).
* `override(networkQuality:)`; a forced `connectionType: none` makes the quality offline too.
* `toJson` carries `networkQuality` and the link estimate.
* `DeviceProfile.i.pick`, `check` and `valueOf` moved into the `DeviceProfileReads` extension; calls are unchanged.

## 1.2.0

* Tier: a failed or slow first read is retried after 2 s, 10 s and 30 s, then on each resume; any read that
  changes a tier input sorts the device again (the delegate's forced tier still wins).
* Resume refreshes no longer wake listeners for drifting values (free RAM and disk, battery inside a 5% step);
  thermal, power saving, motion, accessibility, network and display read on resume reach the live state.
* `DeviceSpecs.isEmulator` (Android and iOS); it does not affect the tier.
* `DeviceProfile.i.memoryPressure` and `DeviceProfileDelegate.onMemoryPressure()` hear every warning, even
  after the memory drops are used up. Android sends pressure only while the app is in front.
* Jank: a frame is slow past max(frame budget × `slowFrameFactor`, `minSlowFrame`), 16.7 ms by default, so a
  healthy 90/120 Hz phone is not flagged. `JankConfig.maxDrops` now caps the drops in force at once, so a later
  slump can drop again after recovery.
* Watchdog: a frame counts for an animation only if it ran through the whole frame; an animation is judged on
  frames where it ran alone when it has enough, otherwise blamed only if frames were slower with it. Animations
  that always run together cut the heaviest kind first.
* `attachMotion` no longer keeps a controller alive; a disposed controller detaches itself and asserts in debug.
* Budget: listeners hear of changes once per frame, outside build, layout and paint; values stay current at
  once. `DeviceLoad` compares by value, so an inline load keeps its room across rebuilds. A shorter `rotate`
  added later turns sooner.
* `DeviceBudgetItem` counts as seen only inside every scroll view around it, on the current route and not in
  an offstage subtree.
* iOS: battery monitoring and the network monitor are shared with other engines and plugins, and turned off
  only by whoever turned them on.
* Flutter 3.44 or newer.

## 1.1.0

* `Duration.motion(kind)` and `Curve.motion(kind, calm:)`: implicit animations sized by the profile; springy
  curves are calmed while reduced (`Curve.isSpringy`).
* `AnimationController.attachMotion(kind, onResume:, stillValue:, watch:)`: an existing controller follows the
  profile and the watchdog without becoming a `MotionController`; `detach()` restores it.

## 1.0.0

* The public API is stable from here on: a change that breaks it raises the major version (semantic versioning).
* `DeviceTierBudget` is now `DeviceTierLimits`, so it is not confused with the load budget; the old name still
  works and is marked deprecated.
* `JankMonitor` is internal now; configure it through `JankConfig`.
* The iOS simulator reports the simulated iPhone's model.
* CI checks format, analysis and tests and builds Android and iOS on every push; pub.dev score 160/160.
* Checked on an Android emulator (4 GB, Android 17: mid), a 2 GB 2-core Android 9 emulator (low) and the
  iOS simulator (high).

## 0.7.1

* Unit and widget tests for the tier rules, the policy, motion rules, rules and keys, the load budget
  (rotation, lists and grids), `MotionController` and the per-animation watchdog; test-only seams
  `DeviceBudget.resetForTest`, `MotionWatchdog.resetForTest` and `MotionWatchdog.addTimingsForTest`.

## 0.7.0

* The latest picked member of a group plays first, below only priority 100 (`acquire(latest:)`, `slot.bump()`).
* `slot.update(priority, share, reducedShare)`.
* `DeviceLoad.rotate`: skipped members of a group take turns, the longest waiting first.
* `DeviceBudgetItem` for lists and grids: room only while on screen, priority from how much shows and how near
  the middle, `pick` on tap.

## 0.6.0

* Battery, network and accessibility listeners start natively only when the app needs them and
  stay on for the session; thermal, battery saver, reduce motion and memory pressure still run
  from `init`. A group starts from a `DeviceRule` that uses it, the network and media presets,
  the budget's low battery and data saver cuts, or reading `DeviceLiveState.battery`,
  `.connection` or `.accessibility`. An unwatched group keeps its init and resume values.
* `DeviceSignalGroup`, `DeviceProfile.i.watch(...)`, `unwatch(...)` and `watchedGroups`.
* New `watchGroups` native method and `DeviceProfileErrors.watchFailed`.
* iOS: the network path monitor and battery monitoring run only while watched; a one-off read
  uses a short-lived monitor.

## 0.5.0

* `DeviceBudget` (`DeviceProfile.i.budget`): features that run at the same time share the device by percent.
  `DeviceLoad(share, priority, reducedShare, group)` and `DeviceBudgetPreset` (tier capacities 40/70/100,
  cuts for battery saver, low battery and data saver, and group limits such as 1/2/4 videos and 2/4/8 sounds).
  The lowest priority features run reduced, then are skipped, and come back when there is room.
* `DeviceBudgetGate`, `acquire` / `release` slots, `wouldRun`, `report`; `MotionController(budget:)` holds
  room only while it runs. The budget starts only when the app first uses it.

## 0.4.0

* `MotionWatchdog`: judges each watched `MotionController` on its own and cuts back only the animation that
  makes frames slow (full, reduced, still), trying again later with a growing wait. `MotionWatchdogConfig` in
  `init`, `watch:` on the controller, `onMotionCapped` on the delegate, `MotionRules.durationForMode`.

## 0.3.0

* New native signals in `DeviceSpecs`: battery level and charging, network type, metered and
  Data Saver / Low Data Mode, display refresh rate, size and density, bold text, high contrast,
  font scale, Android standby bucket and background restriction, iOS Background App Refresh.
  Battery (5% steps), network and accessibility changes stream live into `DeviceLiveState`,
  which every `DeviceProfileState` now carries as `live`. Android adds `ACCESS_NETWORK_STATE`
  (a normal permission, no prompt).
* `pick(low:, mid:, high:)` on `DeviceProfile.i` and `DeviceProfileState`.
* `DeviceRule`, `DeviceValue`, `DeviceKey` and the `DeviceResolver` interface, read with
  `check` and `valueOf`; `featureRules` and `keys` at `init`, `setKeys` later.
* `MediaPreset` and `NetworkPreset`, read as `DeviceProfile.i.media` and `.network`.
* `DeviceProfile.i.override(...)` and `clearOverride()` to see a low-end, hot or saving
  device on a strong phone.
* `toJson()` on `DeviceSpecs`, `DeviceLiveState` and `DeviceProfileState`.
* Memory drops step back up after 5 quiet minutes, jank drops after 10 smooth windows.
* `JankMonitor` is on by default only in profile and release, skips a 5 s warm-up and frames
  while the app is not in front, and reads the refresh rate only when the display changes.
* `DeviceProfileSelector`, `DeviceRuleGate`, and `DeviceProfileBuilder(select:)`; gates and
  motion widgets rebuild only when their own answer changes.
* Drifting specs (free disk, available RAM, battery, network) are read again on resume, at
  most once a minute, or with `DeviceProfile.i.refreshSpecs()`.
* Web, desktop and missing native code fall back to mid defaults without error reports.
* New `DeviceProfileReason` values: `battery`, `network`, `accessibility`, `override`, `refresh`.
  The shortcut reads (`tier`, `imageCacheBytes`…) moved into the `DeviceProfileReads` extension.

## 0.2.0

* `MotionClass` (essential, feedback, decorative, ambient, heavy) and `MotionMode` (still, reduced, full),
  set per tier by configurable `MotionRules` and cut further by battery saver, heat and reduce motion.
* `MotionController`: an `AnimationController` that rests while still, starts again by itself when allowed,
  runs shorter or repaints at 30 fps when reduced.
* `MotionGate` and `MotionBuilder` widgets; `DeviceProfile.i.motionFor` and `motionDurationFor`.

## 0.1.0

* Reads device specs natively on Android (RAM, low-RAM flag, heap limit, CPU cores and clock,
  disk, media performance class, OS level) and iOS (RAM, cores, model id, disk, OS version).
* Sorts the device into a low, mid or high tier with configurable rules.
* Follows thermal state, battery saver / Low Power Mode, reduce motion, animation scale,
  memory pressure and jank, dropping the tier or cutting motion while they last.
* `DeviceProfile.i` singleton with a listenable `DeviceProfileState`, `DeviceProfileBuilder`
  and `DeviceFeatureGate`; a `DeviceProfileDelegate` for remote config, analytics and errors.
