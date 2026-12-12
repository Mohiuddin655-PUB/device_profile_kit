import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../error_codes/device_profile_errors.dart';
import 'device_enums.dart';
import 'device_profile_channel.dart';

/// Which live listener groups the app needs, kept in step with the native side.
///
/// Auto demand (rules, presets, budget and reads of `DeviceLiveState`) stays
/// for the session: a read that happened once is likely to happen again, and
/// stopping a listener the next frame needs would only churn. Explicit demand
/// from `watch` is the only kind `unwatch` takes back.
class SignalDemand {
  SignalDemand._();

  /// The single instance.
  static final SignalDemand i = SignalDemand._();

  final Set<DeviceSignalGroup> _auto = {};
  final Set<DeviceSignalGroup> _explicit = {};
  DeviceProfileChannel? _channel;
  void Function(String code, Object error, StackTrace stack)? _onError;

  bool _quality = false;

  /// Runs once something first uses the network quality, so the engine works it out from then on.
  void Function()? onQuality;

  // What the native side runs now; null when unknown, such as after a restart or a failed send.
  Set<DeviceSignalGroup>? _sent;
  bool _scheduled = false;
  // A failed send is tried again on its own, or a group could stay off all session: nothing else resends
  // until the wanted set changes, and auto demand never changes it again once a group is in.
  Timer? _retry;
  int _failures = 0;
  AppLifecycleListener? _lifecycle;

  /// Waits before each new try of a failed send; after the last, only a resume tries again.
  static const List<Duration> retryDelays = [Duration(seconds: 2), Duration(seconds: 10), Duration(seconds: 30)];

  /// The groups wanted now, from both kinds of demand.
  Set<DeviceSignalGroup> get wanted => {..._auto, ..._explicit};

  /// Notes that kit code uses [group]; cheap enough for every build.
  void auto(DeviceSignalGroup group) {
    if (_auto.contains(group)) return;
    _auto.add(group);
    _schedule();
  }

  /// Whether anything used the network quality yet; until then it stays unknown and costs nothing.
  bool get qualityWanted => _quality;

  /// Notes that kit or app code uses the network quality, which follows the network group.
  void autoQuality() {
    auto(DeviceSignalGroup.network);
    if (_quality) return;
    _quality = true;
    // Later, as the first read may be in a build, where a new snapshot can't be sent.
    scheduleMicrotask(() => onQuality?.call());
  }

  /// Notes that the app asked for [groups] by name.
  void watch(Set<DeviceSignalGroup> groups) {
    if (_explicit.containsAll(groups)) return;
    _explicit.addAll(groups);
    _schedule();
  }

  /// Takes back the app's own ask for [groups]; auto demand stays.
  void unwatch(Set<DeviceSignalGroup> groups) {
    final before = _explicit.length;
    _explicit.removeAll(groups);
    if (_explicit.length != before) _schedule();
  }

  /// Starts sending to [channel]; the native side's set is unknown, so the
  /// wanted set goes out once even when empty, to clear what an earlier run left.
  void attach(DeviceProfileChannel channel, void Function(String code, Object error, StackTrace stack) onError) {
    _channel = channel;
    _onError = onError;
    _sent = null;
    _schedule();
  }

  /// Stops sending; the demand itself is kept for a later init.
  void detach() {
    _channel = null;
    _onError = null;
    _sent = null;
    _retry?.cancel();
    _retry = null;
    _failures = 0;
    _lifecycle?.dispose();
    _lifecycle = null;
  }

  // Many reads land in one build; one message per microtask is enough.
  void _schedule() {
    if (_scheduled || _channel == null) return;
    _scheduled = true;
    scheduleMicrotask(_flush);
  }

  void _flush() {
    _scheduled = false;
    final channel = _channel;
    if (channel == null) return;
    final next = wanted;
    final sent = _sent;
    if (sent != null && setEquals(sent, next)) return;
    _sent = next;
    unawaited(channel.watchGroups(next).then<void>((_) => _failures = 0, onError: _failed));
  }

  void _failed(Object error, StackTrace stack) {
    // Unknown again, so the next send carries the full set.
    _sent = null;
    // No native side at all: trying again can't help.
    if (error is MissingPluginException) return;
    _retryLater();
    try {
      _onError?.call(DeviceProfileErrors.watchFailed, error, stack);
    } on Object {
      // The delegate's error hook failing must not take the kit down with it.
    }
  }

  void _retryLater() {
    // A send that failed after detach has nothing to resend to.
    if (_channel == null) return;
    _lifecycle ??= AppLifecycleListener(onResume: _schedule);
    if (_failures >= retryDelays.length || _retry != null) return;
    _retry = Timer(retryDelays[_failures++], () {
      _retry = null;
      _schedule();
    });
  }
}
