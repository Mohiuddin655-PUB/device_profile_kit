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
