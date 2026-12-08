import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';
import 'package:seed_design_example/stackflow_spa/stackflow_spa.dart';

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
    await tester.runAsync(
      () =>
          (FontLoader('WantedSans')..addFont(
                rootBundle.load('assets/fonts/WantedSansVariable.ttf'),
              ))
              .load(),
    );
    tester.platformDispatcher
      ..textScaleFactorTestValue = 2
      ..platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    await _open(tester, '/result-section', const Size(320, 640));
    expect(tester.takeException(), isNull);
    final result = find.byType(SeedResultSection);
    final context = tester.element(result);
    expect(MediaQuery.textScalerOf(context).scale(10), 20);
    expect(Theme.of(context).brightness, Brightness.dark);
    expect(context.seedTypography.t5Regular.fontFamily, 'WantedSans');
    final scrollable = Scrollable.of(context);
    expect(scrollable.position.maxScrollExtent, greaterThan(0));

    final viewport = find.byType(RefreshIndicator);
    await tester.drag(viewport, const Offset(0, -100));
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
    await tester.drag(viewport, const Offset(0, 300));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(RefreshProgressIndicator), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.byType(RefreshProgressIndicator), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
