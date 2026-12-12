import 'dart:async';

import 'package:device_profile_kit/device_profile_kit.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/kit_harness.dart';

DeviceBudget get budget => DeviceBudget.i;

// Free tiles with no group, so every tile truly seen runs and shows in the report.
const DeviceLoad tile = DeviceLoad(share: 1, priority: 50);

Widget item(String feature) => DeviceBudgetItem(feature: feature, load: tile, builder: (context, mode, _) => Text('$feature ${mode.name}'));

Widget app(Widget home, GlobalKey<NavigatorState> navigator) => WidgetsApp(
  navigatorKey: navigator,
  color: const Color(0xFF000000),
  pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
  home: home,
);

// The test screen is 800 x 600: two rows of 266 px squares show in full, and a quarter of the third.
Widget grid() =>
    GridView.builder(gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3), itemCount: 30, itemBuilder: (context, i) => item('g$i'));

Set<String> running() => budget.report.keys.toSet();

void main() {
  setUp(startKit);
  tearDown(stopKit);

  testWidgets('a pushed route over a grid takes its items off, and popping brings them back', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(app(grid(), navigator));
    await tester.pump();
    expect(running(), {for (var i = 0; i < 9; i++) 'g$i'});
    unawaited(navigator.currentState!.push(PageRouteBuilder<void>(pageBuilder: (context, _, _) => const SizedBox.expand())));
    // Already on the push's first frames, not only once the grid is covered.
    await tester.pump();
    await tester.pump();
    expect(running(), isEmpty);
    await tester.pumpAndSettle();
    expect(running(), isEmpty);
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(running(), {for (var i = 0; i < 9; i++) 'g$i'});
  });

  testWidgets('a carousel tile counts only where both the carousel and the feed show it', (tester) async {
    final feed = ScrollController();
    final carousel = ScrollController();
    addTearDown(feed.dispose);
    addTearDown(carousel.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ListView(
          controller: feed,
          children: [
            const SizedBox(height: 400),
            // 400 px wide on an 800 px screen: tile 2 is on screen, but outside the carousel.
            Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: 400,
                height: 200,
                child: ListView(
                  controller: carousel,
                  scrollDirection: Axis.horizontal,
                  children: [for (var i = 0; i < 6; i++) SizedBox(width: 300, child: item('t$i'))],
                ),
              ),
            ),
            const SizedBox(height: 2000),
          ],
        ),
      ),
    );
    await tester.pump();
    expect(running(), {'t0', 't1'});
    expect(find.text('t2 skipped', skipOffstage: false), findsOneWidget);

    carousel.jumpTo(300);
    await tester.pump();
    await tester.pump();
    expect(running(), {'t1', 't2'});

    // The feed scrolls the carousel off the top while it is still built: the tiles must notice.
    feed.jumpTo(650);
    await tester.pump();
    await tester.pump();
    expect(find.text('t1 skipped', skipOffstage: false), findsOneWidget);
    expect(running(), isEmpty);

    feed.jumpTo(0);
    await tester.pump();
    await tester.pump();
    expect(running(), {'t1', 't2'});
  });

  testWidgets('an item in a muted subtree gives its room back', (tester) async {
    Widget page(bool enabled) => Directionality(
      textDirection: TextDirection.ltr,
      child: TickerMode(enabled: enabled, child: item('hidden_tab')),
    );
    await tester.pumpWidget(page(true));
    await tester.pump();
    expect(running(), {'hidden_tab'});
    await tester.pumpWidget(page(false));
    await tester.pump();
    expect(running(), isEmpty);
    expect(find.text('hidden_tab skipped'), findsOneWidget);
    await tester.pumpWidget(page(true));
    await tester.pump();
    expect(running(), {'hidden_tab'});
  });

  testWidgets('an inline load with the same numbers keeps its room on a rebuild', (tester) async {
    final seen = <DeviceLoadMode>[];
    var share = 1.0;
    late StateSetter rebuild;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return DeviceBudgetItem(
              feature: 'inline',
              // Not const: a new DeviceLoad on every build.
              load: DeviceLoad(share: share, priority: 50),
              builder: (context, mode, _) {
                seen.add(mode);
                return const SizedBox.expand();
              },
            );
          },
        ),
      ),
    );
    await tester.pump();
    var told = 0;
    void count() => told++;
    budget.addListener(count);
    addTearDown(() => budget.removeListener(count));
    seen.clear();
    for (var n = 0; n < 3; n++) {
      rebuild(() {});
      await tester.pump();
    }
    expect(seen, everyElement(DeviceLoadMode.full));
    expect(told, 0);

    // A load that really changes does take room again, at its new share.
    rebuild(() => share = 7);
    await tester.pump();
    await tester.pump();
    expect(budget.used, 7);
  });

  testWidgets('a new feature takes room under its own name', (tester) async {
    Widget page(String feature) => Directionality(textDirection: TextDirection.ltr, child: item(feature));
    await tester.pumpWidget(page('a'));
    await tester.pump();
    expect(running(), {'a'});
    await tester.pumpWidget(page('b'));
    await tester.pump();
    expect(running(), {'b'});
  });

  testWidgets('an inline load on a gate keeps its slot on a rebuild', (tester) async {
    late StateSetter rebuild;
    const share = 2.0;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            // ignore: prefer_const_constructors
            return DeviceBudgetGate(
              feature: 'inline',
              load: DeviceLoad(share: share, priority: 50),
              child: const SizedBox(),
            );
          },
        ),
      ),
    );
    await tester.pump();
    var told = 0;
    void count() => told++;
    budget.addListener(count);
    addTearDown(() => budget.removeListener(count));
    rebuild(() {});
    await tester.pump();
    await tester.pump();
    expect(told, 0);
  });
}
