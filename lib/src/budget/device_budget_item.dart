import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'budget_seen.dart';
import 'device_budget.dart';
import 'device_load.dart';

/// An item in a list or grid, such as a video tile, that takes its room in the [DeviceBudget] only while
/// truly seen: inside every scroll view around it, on the current route, and not in a muted (offstage)
/// subtree. Its priority follows how much of it shows and how near the middle it is, so the best placed
/// items run first; [builder]'s `pick` makes it the latest of its group, such as on a tap.
///
/// It measures again after a scroll, and after a layout change that moves it without one (an item inserted
/// above, a header that grows, the keyboard, the end of a route transition); layout changes are heard through
/// the nearest `ScrollNotificationObserver`, which every `Scaffold` has.
class DeviceBudgetItem extends StatefulWidget {
  /// Creates an item.
  const DeviceBudgetItem({
    super.key,
    required this.feature,
    required this.builder,
    this.load,
    this.minPriority = 10,
    this.maxPriority = 90,
    this.minVisible = 0.2,
  });

  /// The feature's name in the preset, such as `feed_video`.
  final String feature;

  /// Its load, when it isn't in the preset; the priority is replaced by the visibility one.
  final DeviceLoad? load;

  /// Builds for the current mode; skipped while off screen or out of room.
  final Widget Function(BuildContext context, DeviceLoadMode mode, VoidCallback pick) builder;

  /// Priority of an item that barely shows at the edge.
  final double minPriority;

  /// Priority of an item fully shown in the middle.
  final double maxPriority;

  /// Share of the item that must show before it takes room.
  final double minVisible;

  @override
  State<DeviceBudgetItem> createState() => _DeviceBudgetItemState();
}

class _DeviceBudgetItemState extends State<DeviceBudgetItem> with LayoutWakeups<DeviceBudgetItem> {
  DeviceBudgetSlot? _slot;
  List<ScrollableState> _scrollables = const [];
  // Kept apart from _scrollables: a scroll view given a new controller has already swapped its position.
  List<ScrollPosition> _positions = const [];
  Size _screen = Size.zero;
  // Under a pushed route, in a route being popped or in a muted subtree, nothing of it is seen even though it
  // still lays out.
  bool _seen = true;
  bool _queued = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _seen = budgetSeen(context);
    _screen = MediaQuery.sizeOf(context);
    _listen(_enclosing());
    followLayout();
    _queue();
  }

  @override
  void didUpdateWidget(DeviceBudgetItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    // DeviceLoad compares by value, so an inline load rebuilt with the same numbers keeps its room.
    if (oldWidget.feature != widget.feature || oldWidget.load != widget.load) _drop(rebuild: false);
    _queue();
  }

  @override
  void dispose() {
    _listen(const []);
    _drop(rebuild: false);
    super.dispose();
  }

  // Every scroll view around the item, nearest first: a tile in a carousel inside a feed is seen only
  // where both show it.
  List<ScrollableState> _enclosing() {
    // Depends on the nearest of each axis, so a scroll view given a new controller is followed.
    Scrollable.maybeOf(context, axis: Axis.vertical);
    Scrollable.maybeOf(context, axis: Axis.horizontal);
    final found = <ScrollableState>[];
    for (var s = Scrollable.maybeOf(context); s != null; s = s.context.findAncestorStateOfType<ScrollableState>()) {
      found.add(s);
    }
    return found;
  }

  void _listen(List<ScrollableState> scrollables) {
    for (final position in _positions) {
      position.removeListener(_queue);
    }
    _scrollables = scrollables;
    _positions = [for (final s in scrollables) s.position..addListener(_queue)];
  }

  @override
  void onLayoutMoved() => _queue();

  // One measure per frame, however many scroll events it brings.
  void _queue() {
    if (_queued) return;
    _queued = true;
    final scheduler = SchedulerBinding.instance;
    scheduler.addPostFrameCallback((_) {
      _queued = false;
      if (mounted) _measure();
    });
    scheduler.ensureVisualUpdate();
  }

  void _measure() {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize || box.size.isEmpty) return;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    final visible = _seen ? _visible(rect) : 0.0;
    if (visible < widget.minVisible || visible == 0) {
      _drop();
      return;
    }
    final screen = Offset.zero & _screen;
    final reach = screen.size.shortestSide / 2 + screen.size.longestSide / 2;
    final nearMiddle = 1 - math.min(1.0, (rect.center - screen.center).distance / reach);
    final score = visible * 0.6 + nearMiddle * 0.4;
    final priority = widget.minPriority + (widget.maxPriority - widget.minPriority) * score;
    final slot = _slot;
    if (slot == null) {
      final base = widget.load ?? DeviceBudget.i.preset.loads[widget.feature] ?? const DeviceLoad(share: 0, priority: 0);
      _slot = DeviceBudget.i.acquire(widget.feature, load: base.copyWith(priority: priority), latest: false)..addListener(_rebuild);
      _rebuild();
    } else if ((slot.load.priority - priority).abs() >= 1) {
      slot.update(priority: priority);
    }
  }

  // The share of [rect] left after clipping to the screen and to every scroll view's viewport.
  double _visible(Rect rect) {
    var shown = rect.intersect(Offset.zero & _screen);
    for (final s in _scrollables) {
      final viewport = s.context.findRenderObject();
      if (viewport is! RenderBox || !viewport.attached || !viewport.hasSize) continue;
      shown = shown.intersect(viewport.localToGlobal(Offset.zero) & viewport.size);
    }
    if (shown.isEmpty) return 0;
    return (shown.width * shown.height) / (rect.width * rect.height);
  }

  void _drop({bool rebuild = true}) {
    final slot = _slot;
    if (slot == null) return;
    _slot = null;
    slot
      ..removeListener(_rebuild)
      ..release();
    if (rebuild) _rebuild();
  }

  void _rebuild() => setState(() {});

  // A tap on an item that is out of room still counts: it takes room now and plays first.
  void _pick() {
    if (_slot == null) _measure();
    _slot?.bump();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _slot?.value ?? DeviceLoadMode.skipped, _pick);
}
