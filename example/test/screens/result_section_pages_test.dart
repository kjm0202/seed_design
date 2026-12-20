import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';
import 'package:seed_design_example/stackflow_spa/stackflow_spa.dart';

import '../support/example_test_fonts.dart';

Future<void> _open(WidgetTester tester, String route, Size size) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(const StackflowSpaApp());
  await tester.pumpAndSettle();
  tester.state<NavigatorState>(find.byType(Navigator)).pushNamed(route);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('enlarged result section scrolls to both actions', (
    tester,
  ) async {
    await tester.runAsync(loadExampleTestFonts);
    tester.platformDispatcher
      ..textScaleFactorTestValue = 2
      ..platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    // Keep both the full-height view and a shorter, scrolling viewport.
    await _open(tester, '/result-section', const Size(320, 640));
    expect(tester.takeException(), isNull);
    final result = find.byType(SeedResultSection);
    final context = tester.element(result);
    expect(MediaQuery.textScalerOf(context).scale(10), 20);
    expect(Theme.of(context).brightness, Brightness.dark);
    expect(context.seedTypography.t5Regular.fontFamily, 'WantedSans');
    tester.view.physicalSize = const Size(320, 560);
    await tester.pumpAndSettle();
    final scrollable = Scrollable.of(context);
    expect(scrollable.position.maxScrollExtent, greaterThan(0));

    final viewport = find.byType(SeedPullToRefresh);
    // The browser test font can add several wrapped lines at 2×.
    final distance = kIsWeb ? scrollable.position.maxScrollExtent + 100 : 100.0;
    await tester.drag(viewport, Offset(0, -distance));
    await tester.pumpAndSettle();
    expect(
      scrollable.position.pixels,
      closeTo(scrollable.position.maxScrollExtent, 1),
    );
    final secondary = find.widgetWithText(SeedButton, 'medium으로 전환');
    expect(secondary.hitTestable(), findsOneWidget);
    await tester.tap(secondary);
    await tester.pumpAndSettle();
    expect(
      tester.widget<SeedResultSection>(result).size,
      SeedResultSectionSize.medium,
    );

    final primary = find.widgetWithText(SeedButton, '에셋 숨김');
    await tester.ensureVisible(primary);
    await tester.pumpAndSettle();
    await tester.tap(primary.hitTestable());
    await tester.pumpAndSettle();
    expect(tester.widget<SeedResultSection>(result).asset, isNull);
    expect(find.widgetWithText(SeedButton, '에셋 표시'), findsOneWidget);

    tester.platformDispatcher.textScaleFactorTestValue = 1;
    await tester.pumpAndSettle();
    final contents = find.descendant(of: result, matching: find.byType(Column));
    expect(scrollable.position.maxScrollExtent, 0);
    expect(
      tester.getCenter(contents.first).dy,
      closeTo(tester.getCenter(viewport).dy, 1),
    );
    final idle = tester.getCenter(contents.first);
    final gesture = await tester.startGesture(tester.getCenter(viewport));
    await gesture.moveBy(const Offset(0, 24));
    await gesture.moveBy(const Offset(0, 200));
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final indicator = find.byType(SeedProgressCircle);
    expect(tester.widget<SeedProgressCircle>(indicator).value, isNull);
    expect(tester.getCenter(contents.first).dy, greaterThan(idle.dy));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(tester.widget<SeedProgressCircle>(indicator).value, 0);
    expect(tester.getCenter(contents.first), idle);
    expect(tester.takeException(), isNull);
  });
}
