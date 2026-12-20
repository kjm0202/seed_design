import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';
import 'package:seed_design_example/stackflow_spa/stackflow_spa.dart';

import '../support/example_test_fonts.dart';

void main() {
  setUpAll(loadExampleTestFonts);

  testWidgets('Menu dialog actions fit the footer and open the menu', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(440, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const StackflowSpaApp());
    await tester.pumpAndSettle();
    tester.state<NavigatorState>(find.byType(Navigator)).pushNamed('/menu');
    await tester.pumpAndSettle();

    for (final heading in ['Basic Trigger', 'Placement']) {
      expect(tester.getSize(find.text(heading)).height, closeTo(22, 1));
    }

    final openDialog = find.widgetWithText(SeedButton, 'AlertDialog 열기');
    await tester.scrollUntilVisible(openDialog, 350);
    await tester.pumpAndSettle();
    await tester.tap(openDialog);
    await tester.pumpAndSettle();

    final footer = find.byType(SeedResponsivePair);
    final actions = find.descendant(
      of: footer,
      matching: find.byType(SeedButton),
    );
    expect(actions, findsNWidgets(2));
    final openMenu = actions.first;
    final confirm = actions.last;
    expect(tester.getSize(openMenu), tester.getSize(confirm));
    if (kIsWeb) {
      // "Open Menu" in the browser test font exceeds the 112dp slot.
      // ResponsivePair stacks in reverse order, using the full footer width.
      final pair = tester.getRect(footer);
      expect(tester.getRect(confirm).topLeft, pair.topLeft);
      expect(tester.getRect(openMenu).bottomRight, pair.bottomRight);
      expect(tester.getSize(openMenu).width, pair.width);
      expect(
        tester.getTopLeft(openMenu).dy - tester.getBottomLeft(confirm).dy,
        8,
      );
    } else {
      expect(tester.getTopLeft(openMenu).dy, tester.getTopLeft(confirm).dy);
      expect(
        tester.getTopLeft(confirm).dx - tester.getTopRight(openMenu).dx,
        8,
      );
    }

    await tester.tap(openMenu);
    await tester.pumpAndSettle();
    expect(find.byType(SeedMenu), findsOneWidget);
    expect(find.text('추가').hitTestable(), findsOneWidget);
  });
}
