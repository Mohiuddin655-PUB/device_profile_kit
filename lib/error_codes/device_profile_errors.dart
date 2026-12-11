/// Error codes passed to `DeviceProfileDelegate.onError`.
abstract final class DeviceProfileErrors {
  /// Reading the specs failed; the profile fell back to the mid tier.
  static const String specsFailed = 'device_profile/specs_failed';

  /// Reading the specs took too long; the profile fell back to the mid tier.
  static const String specsTimeout = 'device_profile/specs_timeout';

  /// Reading the drifting specs again failed; the profile keeps the last ones.
  static const String refreshFailed = 'device_profile/refresh_failed';

  /// The live signals stream failed; the profile keeps its last state.
  static const String signalsFailed = 'device_profile/signals_failed';

  /// Telling the native side which live listener groups to run failed;
  /// those groups keep their last values until the next try.
  static const String watchFailed = 'device_profile/watch_failed';

  /// The delegate's own code threw; its answer was ignored.
  static const String delegateFailed = 'device_profile/delegate_failed';
}
