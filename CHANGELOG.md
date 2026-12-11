## 0.1.0

* Reads device specs natively on Android (RAM, low-RAM flag, heap limit, CPU cores and clock,
  disk, media performance class, OS level) and iOS (RAM, cores, model id, disk, OS version).
* Sorts the device into a low, mid or high tier with configurable rules.
* Follows thermal state, battery saver / Low Power Mode, reduce motion, animation scale,
  memory pressure and jank, dropping the tier or cutting motion while they last.
* `DeviceProfile.i` singleton with a listenable `DeviceProfileState`, `DeviceProfileBuilder`
  and `DeviceFeatureGate`; a `DeviceProfileDelegate` for remote config, analytics and errors.
