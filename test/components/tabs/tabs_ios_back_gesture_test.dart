import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

const _previousScreen = Key('previous-screen');
const _pager = Key('tabs-pager');
final _ios = TargetPlatformVariant({TargetPlatform.iOS});

Future<MaterialPageRoute<void>> _openTabs(
  WidgetTester tester, {
  required int initialIndex,
  required List<int> selections,
  required List<String> swipes,
  bool firstRoute = false,
  bool canPop = true,
  TextDirection direction = TextDirection.ltr,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.reset);

  final navigator = GlobalKey<NavigatorState>();
  // On iOS, MaterialPageRoute uses the Cupertino page transition and back drag.
  final route = MaterialPageRoute<void>(
    builder: (_) => Scaffold(
      body: PopScope(
        canPop: canPop,
        child: SeedTabsView(
          key: _pager,
          initialIndex: initialIndex,
          carousel: true,
          onTabSelected: selections.add,
          onSwipeStart: () => swipes.add('start'),
          onSwipeEnd: () => swipes.add('end'),
          items: const [
            SeedTabItem(label: 'First tab'),
            SeedTabItem(label: 'Middle tab'),
            SeedTabItem(label: 'Last tab'),
          ],
          children: const [
            Text('First panel'),
            Text('Middle panel'),
            Text('Last panel'),
          ],
        ),
      ),
    ),
  );
  await tester.pumpWidget(
    MaterialApp(
      theme: SeedThemeData.light().toThemeData(),
      navigatorKey: navigator,
      builder: (_, child) =>
          Directionality(textDirection: direction, child: child!),
      onGenerateRoute: (_) => firstRoute
          ? route
          : MaterialPageRoute<void>(
              builder: (_) => const Scaffold(key: _previousScreen),
            ),
    ),
  );
  if (!firstRoute) navigator.currentState!.push(route);
  await tester.pumpAndSettle();
  return route;
}

Future<TestGesture> _dragTowardEnd(
  WidgetTester tester, {
  double inset = 8,
  TextDirection direction = TextDirection.ltr,
}) async {
  final bounds = tester.getRect(find.byType(PageView));
  final ltr = direction == TextDirection.ltr;
  final start = ltr ? bounds.left + inset : bounds.right - inset;
  final step = bounds.width * (ltr ? .19 : -.19);
  final gesture = await tester.startGesture(Offset(start, bounds.center.dy));
  for (var i = 0; i < 4; i++) {
    await gesture.moveBy(Offset(step, 0));
    await tester.pump(const Duration(milliseconds: 100));
  }
  return gesture;
}

void main() {
  for (final (initialIndex, direction) in [
    (0, TextDirection.ltr),
    (1, TextDirection.ltr),
    (1, TextDirection.rtl),
  ]) {
    testWidgets(
      'start-edge drag pops from index $initialIndex in ${direction.name}',
      (tester) async {
        final selections = <int>[];
        final swipes = <String>[];
        final route = await _openTabs(
          tester,
          initialIndex: initialIndex,
          direction: direction,
          selections: selections,
          swipes: swipes,
        );
        expect(route.popGestureEnabled, isTrue);

        final gesture = await _dragTowardEnd(tester, direction: direction);
        expect(route.popGestureInProgress, isTrue);
        final pager = tester.widget<PageView>(find.byType(PageView));
        expect(pager.controller!.page, initialIndex);
        await gesture.up();
        await tester.pumpAndSettle();

        expect(find.byKey(_previousScreen), findsOneWidget);
        expect(find.byKey(_pager), findsNothing);
        expect(selections, isEmpty);
        expect(swipes, isEmpty);
      },
      variant: _ios,
    );
  }

  for (final (description, firstRoute, canPop, inset) in [
    ('on the first route', true, true, 8.0),
    ('with PopScope blocking pop', false, false, 8.0),
    ('just beyond the Cupertino edge area', false, true, 24.0),
  ]) {
    testWidgets('drag changes the tab $description', (tester) async {
      final selections = <int>[];
      final swipes = <String>[];
      final route = await _openTabs(
        tester,
        initialIndex: 1,
        firstRoute: firstRoute,
        canPop: canPop,
        selections: selections,
        swipes: swipes,
      );
      expect(route.popGestureEnabled, !firstRoute && canPop);

      final gesture = await _dragTowardEnd(tester, inset: inset);
      expect(route.popGestureInProgress, isFalse);
      await gesture.up();
      await tester.pumpAndSettle();

      expect(route.isCurrent, isTrue);
      expect(selections, [0]);
      expect(swipes, ['start', 'end']);
      final pager = tester.widget<PageView>(find.byType(PageView));
      expect(pager.controller!.page, 0);
    }, variant: _ios);
  }
}
