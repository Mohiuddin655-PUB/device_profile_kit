part of 'device_budget.dart';

/// A running feature's hold on the [DeviceBudget]; [release] it when the feature stops.
class DeviceBudgetSlot extends ChangeNotifier implements ValueListenable<DeviceLoadMode> {
  DeviceBudgetSlot._(this.feature, this._load, this._order);

  /// The feature's name.
  final String feature;

  DeviceLoad _load;
  final int _order;
  // When it was last started or picked by the user; 0 = never picked. The latest of a group plays first.
  int _touched = 0;
  // When it last had a rotation turn; the longest waiting goes next.
  int _lastTurn = 0;
  DeviceLoadMode _mode = DeviceLoadMode.full;
  bool _released = false;

  /// What it costs and how much it matters.
  DeviceLoad get load => _load;

  /// How the feature may run right now.
  @override
  DeviceLoadMode get value => _mode;

  /// Changes what it costs or how much it matters, such as a higher priority while it is most in view.
  void update({double? priority, double? share, double? reducedShare}) {
    if (_released) return;
    final next = _load.copyWith(priority: priority, share: share, reducedShare: reducedShare);
    if (next.priority == _load.priority && next.share == _load.share && next.lightShare == _load.lightShare) return;
    _load = next;
    DeviceBudget.i._share();
  }

  /// Makes it the latest of its group, such as when the user taps it: it plays before every other member,
  /// below only priority 100.
  void bump() {
    if (_released) return;
    _touched = DeviceBudget.i._tick();
    DeviceBudget.i._share();
  }

  void _set(DeviceLoadMode mode) {
    if (mode == _mode) return;
    _mode = mode;
    notifyListeners();
  }

  /// Gives the room back, so lower features may come back.
  void release() {
    if (_released) return;
    _released = true;
    DeviceBudget.i._release(this);
  }
}
