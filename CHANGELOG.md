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
