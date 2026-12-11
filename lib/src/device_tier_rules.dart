import 'device_enums.dart';
import 'device_specs.dart';

// Phones report less RAM than their sold size (a 3 GB phone shows about 2.8),
// so each threshold sits half a GB under the sold size it stands for.
const int _mb = 1024 * 1024;

/// Thresholds that sort [DeviceSpecs] into a [DeviceTier].
///
/// Android scores RAM, CPU clock and OS level 0..2 each and adds them up,
/// because no single number predicts smoothness there. iOS devices are far
/// more uniform, so RAM alone is enough.
class DeviceTierRules {
  /// Creates rules; the defaults suit most apps.
  const DeviceTierRules({
    this.androidLowRamBytes = 2560 * _mb,
    this.ramMidBytes = 3584 * _mb,
    this.ramHighBytes = 5632 * _mb,
    this.cpuMidMhz = 2000,
    this.cpuHighMhz = 2600,
    this.sdkMid = 28,
    this.sdkHigh = 31,
    this.lowMaxScore = 2,
    this.midMaxScore = 4,
    this.mediaClassMid = 31,
    this.mediaClassHigh = 33,
    this.iosLowRamBytes = 2560 * _mb,
    this.iosHighRamBytes = 3584 * _mb,
  });

  /// Android RAM below this is always [DeviceTier.low].
  final int androidLowRamBytes;

  /// Android RAM at or above this scores 1.
  final int ramMidBytes;

  /// Android RAM at or above this scores 2.
  final int ramHighBytes;

  /// CPU clock at or above this scores 1.
  final int cpuMidMhz;

  /// CPU clock at or above this scores 2.
  final int cpuHighMhz;

  /// Android API level at or above this scores 1.
  final int sdkMid;

  /// Android API level at or above this scores 2.
  final int sdkHigh;

  /// Total score up to this is [DeviceTier.low].
  final int lowMaxScore;

  /// Total score up to this is [DeviceTier.mid]; above is [DeviceTier.high].
  final int midMaxScore;

  /// Media performance class at or above this lifts the tier to at least mid.
  final int mediaClassMid;

  /// Media performance class at or above this lifts the tier to high.
  final int mediaClassHigh;

  /// iOS RAM below this is [DeviceTier.low].
  final int iosLowRamBytes;

  /// iOS RAM at or above this is [DeviceTier.high].
  final int iosHighRamBytes;

  /// The tier for [specs]; [DeviceTier.mid] when RAM is unknown.
  DeviceTier classify(DeviceSpecs specs) {
    if (specs.totalRamBytes <= 0) return DeviceTier.mid;
    if (specs.isIos) return _classifyIos(specs.totalRamBytes);
    return _classifyAndroid(specs);
  }

  DeviceTier _classifyIos(int ram) {
    if (ram < iosLowRamBytes) return DeviceTier.low;
    if (ram < iosHighRamBytes) return DeviceTier.mid;
    return DeviceTier.high;
  }

  DeviceTier _classifyAndroid(DeviceSpecs specs) {
    if (specs.lowRamDevice || specs.totalRamBytes < androidLowRamBytes) {
      return DeviceTier.low;
    }
    final score = _ramScore(specs.totalRamBytes) + _cpuScore(specs.cpuMaxFreqMhz) + _sdkScore(specs.sdkInt);
    final scored = score <= lowMaxScore
        ? DeviceTier.low
        : score <= midMaxScore
        ? DeviceTier.mid
        : DeviceTier.high;
    return _liftByMediaClass(scored, specs.mediaPerformanceClass);
  }

  // The media performance class is the vendor's own certified promise, so it
  // may only raise the scored tier, never lower it.
  DeviceTier _liftByMediaClass(DeviceTier tier, int mediaClass) {
    if (mediaClass >= mediaClassHigh) return DeviceTier.high;
    if (mediaClass >= mediaClassMid && tier == DeviceTier.low) return DeviceTier.mid;
    return tier;
  }

  int _ramScore(int ram) => ram < ramMidBytes
      ? 0
      : ram < ramHighBytes
      ? 1
      : 2;

  // Unknown clocks (unreadable sysfs) score in the middle rather than punish.
  int _cpuScore(int mhz) {
    if (mhz <= 0) return 1;
    if (mhz < cpuMidMhz) return 0;
    if (mhz < cpuHighMhz) return 1;
    return 2;
  }

  int _sdkScore(int sdk) => sdk < sdkMid
      ? 0
      : sdk < sdkHigh
      ? 1
      : 2;
}
