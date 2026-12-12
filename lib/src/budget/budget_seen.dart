import 'package:flutter/widgets.dart';

/// Whether anything at [context] can be seen at all: on the current route (not under a pushed one, nor in one
/// being popped) and not in a muted subtree (a covered route kept alive, a hidden tab), which turns tickers off.
/// Reading it makes [context] depend on both, so `didChangeDependencies` runs again when either changes.
bool budgetSeen(BuildContext context) => (ModalRoute.isCurrentOf(context) ?? true) && TickerMode.valuesOf(context).enabled;

/// Wakes a [State] when its layout may have moved without a scroll: the content or viewport of a scroll view
/// changed size (an item inserted above, a header that grows), the keyboard opened, or a route transition
/// ended. Only these events wake it, so nothing runs per frame while nothing moves.
mixin LayoutWakeups<T extends StatefulWidget> on State<T> {
  ScrollNotificationObserverState? _observer;
  ModalRoute<Object?>? _route;

  /// Called when the layout may have moved; measure again here, at most once per frame.
  void onLayoutMoved();

  /// Follows the nearest `ScrollNotificationObserver` (every `Scaffold` has one), the keyboard and the route;
  /// call it from `didChangeDependencies`.
  void followLayout() {
    MediaQuery.viewInsetsOf(context);
    _follow(ScrollNotificationObserver.maybeOf(context), ModalRoute.of(context));
  }

  @override
  void dispose() {
    _follow(null, null);
    super.dispose();
  }

  void _follow(ScrollNotificationObserverState? observer, ModalRoute<Object?>? route) {
    if (!identical(observer, _observer)) {
      _observer?.removeListener(_onScroll);
      _observer = observer?..addListener(_onScroll);
    }
    if (identical(route, _route)) return;
    _route?.animation?.removeStatusListener(_onRoute);
    _route?.secondaryAnimation?.removeStatusListener(_onRoute);
    _route = route;
    route?.animation?.addStatusListener(_onRoute);
    route?.secondaryAnimation?.addStatusListener(_onRoute);
  }

  // A ScrollMetricsNotification reaches observers as an update without a delta; real scrolls carry one, and
  // the item already hears those from its scroll positions.
  void _onScroll(ScrollNotification notification) {
    if (notification is ScrollUpdateNotification && notification.scrollDelta == null) onLayoutMoved();
  }

  void _onRoute(AnimationStatus status) {
    if (!status.isAnimating) onLayoutMoved();
  }
}
