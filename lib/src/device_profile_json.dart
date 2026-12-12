import '../keys/device_profile_json_keys.dart';
import '../keys/device_profile_keys.dart';
import 'device_live_state.dart';
import 'device_profile_state.dart';

/// [state] as JSON with stable keys; enums by name.
Map<String, Object?> profileStateToJson(DeviceProfileState state) => {
  DeviceProfileJsonKeys.tier: state.tier.name,
  DeviceProfileJsonKeys.baseTier: state.baseTier.name,
  DeviceProfileJsonKeys.motion: state.motion.name,
  DeviceProfileJsonKeys.blur: state.blur,
  DeviceProfileJsonKeys.backdropBlur: state.backdropBlur,
  DeviceProfileJsonKeys.shaders: state.shaders,
  DeviceProfileJsonKeys.particles: state.particles,
  DeviceProfileJsonKeys.autoplayVideo: state.autoplayVideo,
  DeviceProfileJsonKeys.decorativeMotion: state.decorativeMotion,
  DeviceProfileJsonKeys.imageCacheBytes: state.imageCacheBytes,
  DeviceProfileJsonKeys.imageCacheCount: state.imageCacheCount,
  DeviceProfileJsonKeys.diskCacheBytes: state.diskCacheBytes,
  DeviceProfileJsonKeys.listCacheExtent: state.listCacheExtent,
  DeviceProfileJsonKeys.lowStorage: state.lowStorage,
  DeviceProfileJsonKeys.live: state.live.toJson(),
  DeviceProfileJsonKeys.specs: state.specs.toJson(),
};

/// [live] as JSON with stable keys; the thermal level by name.
Map<String, Object?> liveStateToJson(DeviceLiveState live) => {
  DeviceProfileKeys.thermal: live.thermal.name,
  DeviceProfileKeys.powerSave: live.powerSave,
  DeviceProfileKeys.reduceMotion: live.reduceMotion,
  DeviceProfileKeys.animationScale: live.animationScale,
  DeviceProfileJsonKeys.memoryDrops: live.memoryDrops,
  DeviceProfileJsonKeys.jankDrops: live.jankDrops,
  ...peekBattery(live).toJson(),
  ...peekConnection(live).toJson(),
  ...peekAccessibility(live).toJson(),
  DeviceProfileJsonKeys.networkQuality: peekNetworkQuality(live).name,
};
