import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';
import 'package:seed_design_example/stackflow_spa/stackflow_spa.dart';

void main() {
  setUpAll(() async {
    await (FontLoader(
      'WantedSans',
    )..addFont(rootBundle.load('assets/fonts/WantedSansVariable.ttf'))).load();
  });

  testWidgets('Menu dialog actions share the footer row and open the menu', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(440, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const StackflowSpaApp());
    await tester.pumpAndSettle();
    tester.state<NavigatorState>(find.byType(Navigator)).pushNamed('/menu');
    await tester.pumpAndSettle();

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
    expect(tester.getTopLeft(openMenu).dy, tester.getTopLeft(confirm).dy);
    expect(tester.getTopLeft(confirm).dx - tester.getTopRight(openMenu).dx, 8);

    await tester.tap(openMenu);
    await tester.pumpAndSettle();
    expect(find.byType(SeedMenu), findsOneWidget);
    expect(find.text('추가').hitTestable(), findsOneWidget);
  });
}
