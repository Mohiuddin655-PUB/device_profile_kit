import 'dart:async';

import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/kit_harness.dart';

const DeviceLoad tile = DeviceLoad(share: 1, priority: 50);

Set<String> running() => DeviceBudget.i.report.keys.toSet();

Widget item(String feature) => DeviceBudgetItem(feature: feature, load: tile, builder: (context, mode, _) => Text('$feature ${mode.name}'));

Widget gate(String feature) => DeviceBudgetGate(feature: feature, load: tile, skipped: Text('$feature off'), child: Text('$feature on'));

Widget app(Widget home, GlobalKey<NavigatorState> navigator) => WidgetsApp(
  navigatorKey: navigator,
  color: const Color(0xFF000000),
  pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
  home: home,
);

void main() {
  setUp(startKit);
  tearDown(stopKit);

  testWidgets('a gate gives its room back under a pushed route and takes it again on pop', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(app(gate('wallpaper'), navigator));
    expect(running(), {'wallpaper'});
    unawaited(navigator.currentState!.push(PageRouteBuilder<void>(pageBuilder: (context, _, _) => const SizedBox.expand())));
    await tester.pumpAndSettle();
    expect(running(), isEmpty);
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(running(), {'wallpaper'});
    expect(find.text('wallpaper on'), findsOneWidget);
  });

  testWidgets('a gate in a muted subtree holds no room', (tester) async {
    Widget page(bool enabled) => Directionality(
      textDirection: TextDirection.ltr,
      child: TickerMode(enabled: enabled, child: gate('hidden_tab')),
    );
    await tester.pumpWidget(page(false));
    expect(running(), isEmpty);
    expect(find.text('hidden_tab off'), findsOneWidget);
    await tester.pumpWidget(page(true));
    expect(running(), {'hidden_tab'});
    await tester.pumpWidget(page(false));
    expect(running(), isEmpty);
  });

  testWidgets('an item moved by a layout change, without a scroll, measures again', (tester) async {
    final header = ValueNotifier<double>(0);
    addTearDown(header.dispose);
    // Built once, so only the header's change can move it: the item itself is never rebuilt.
    final video = item('video');
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ScrollNotificationObserver(
          child: ListView(
            children: [
              ValueListenableBuilder<double>(
                valueListenable: header,
                builder: (context, height, _) => SizedBox(height: height),
              ),
              SizedBox(height: 200, child: video),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    expect(running(), {'video'});
    // 30 of its 200 px still show: under minVisible, yet inside the cache extent, so it stays built.
    header.value = 570;
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(running(), isEmpty);
    header.value = 0;
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(running(), {'video'});
  });

  testWidgets('an item on a route sliding in takes its room once the transition ends', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(app(const SizedBox.expand(), navigator));
    unawaited(
      navigator.currentState!.push(
        PageRouteBuilder<void>(
          transitionDuration: const Duration(milliseconds: 300),
          pageBuilder: (context, _, _) => item('slide'),
          transitionsBuilder: (context, animation, _, child) => SlideTransition(
            position: Tween(begin: const Offset(1, 0), end: Offset.zero).animate(animation),
            child: child,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    // Still off screen on the right on its first frames.
    expect(running(), isEmpty);
    await tester.pumpAndSettle();
    await tester.pump();
    expect(running(), {'slide'});
  });
}
