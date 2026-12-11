import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'device_budget.dart';
import 'device_load.dart';

/// An item in a list or grid, such as a video tile, that takes its room in the [DeviceBudget] only while
/// on screen. Its priority follows how much of it shows and how near the middle it is, so the best placed
/// items run first; [builder]'s `pick` makes it the latest of its group, such as on a tap.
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

class _DeviceBudgetItemState extends State<DeviceBudgetItem> {
  DeviceBudgetSlot? _slot;
  ScrollPosition? _position;
  bool _queued = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final position = Scrollable.maybeOf(context)?.position;
    if (position != _position) {
      _position?.removeListener(_queue);
      _position = position?..addListener(_queue);
    }
    _queue();
  }

  @override
  void dispose() {
    _position?.removeListener(_queue);
    _drop(rebuild: false);
    super.dispose();
  }

  // One measure per frame, however many scroll events it brings.
  void _queue() {
    if (_queued) return;
    _queued = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _queued = false;
      if (mounted) _measure();
    });
  }

  void _measure() {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize || box.size.isEmpty) return;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    final screen = Offset.zero & MediaQuery.sizeOf(context);
    final shown = rect.intersect(screen);
    final visible = shown.isEmpty ? 0.0 : (shown.width * shown.height) / (rect.width * rect.height);
    if (visible < widget.minVisible) {
      _drop();
      return;
    }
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
